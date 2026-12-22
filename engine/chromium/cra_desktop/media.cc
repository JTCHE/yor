#include "cra_desktop/media.h"

#include <algorithm>
#include <cstdint>
#include <memory>
#include <utility>
#include <vector>

#include "base/files/file.h"
#include "base/files/file_path.h"
#include "base/files/file_util.h"
#include "base/functional/bind.h"
#include "base/json/json_reader.h"
#include "base/memory/self_deleting.h"
#include "base/no_destructor.h"
#include "base/task/thread_pool.h"
#include "build/build_config.h"
#include "content/public/browser/file_url_loader.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/interface_ui.h"
#include "cra_desktop/shell_library.h"
#include "mojo/public/cpp/bindings/pending_receiver.h"
#include "mojo/public/cpp/bindings/remote.h"
#include "net/base/filename_util.h"
#include "net/base/net_errors.h"
#include "net/http/http_response_headers.h"
#include "net/http/http_version.h"
#include "net/traffic_annotation/network_traffic_annotation.h"
#include "services/data_decoder/public/cpp/data_decoder.h"
#include "services/data_decoder/public/cpp/decode_image.h"
#include "services/network/public/cpp/resource_request.h"
#include "services/network/public/cpp/self_deleting_url_loader_factory.h"
#include "services/network/public/cpp/url_loader_completion_status.h"
#include "services/network/public/mojom/url_loader.mojom.h"
#include "services/network/public/mojom/url_loader_factory.mojom.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/size.h"
#include "url/gurl.h"
#include "url/origin.h"

#if BUILDFLAG(IS_WIN)
#include <windows.h>
#endif

namespace cra_desktop {
namespace {

// On the main thread.
std::vector<base::FilePath>& Folders() {
  static base::NoDestructor<std::vector<base::FilePath>> folders;
  return *folders;
}

// Files anywhere whose small picture the interface may show: the pictures in its downloads list.
std::vector<base::FilePath>& Files() {
  static base::NoDestructor<std::vector<base::FilePath>> files;
  return *files;
}

// The file `path` names once its links are followed, when it is right in one of `folders` and a picture or a video; else none.
base::FilePath Allowed(const std::vector<base::FilePath>& folders, const std::string& path) {
  base::FilePath file;
  base::File::Info about;
  if (!base::NormalizeFilePath(PathFromShell(path), &file) || MediaType(PathToShell(file)).empty() || !base::GetFileInfo(file, &about) ||
      about.is_directory) {
    return base::FilePath();
  }
  const bool shown = std::ranges::any_of(folders, [&](const base::FilePath& each) {
    base::FilePath folder;
    return base::NormalizeFilePath(each, &folder) && folder == file.DirName();
  });
  return shown ? file : base::FilePath();
}

// Kept by OneDrive or another cloud: reading it brings it down, which is not worth a small picture nobody asked for.
bool IsAway(const base::FilePath& file) {
#if BUILDFLAG(IS_WIN)
  const DWORD attributes = ::GetFileAttributesW(file.value().c_str());
  return attributes != INVALID_FILE_ATTRIBUTES &&
         (attributes & (FILE_ATTRIBUTE_OFFLINE | FILE_ATTRIBUTE_RECALL_ON_OPEN | FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS)) != 0;
#else
  return false;
#endif
}

std::optional<std::vector<uint8_t>> ReadPicture(const std::vector<base::FilePath>& folders, const std::vector<base::FilePath>& files, const std::string& path) {
  // Before `Allowed`, which opens it.
  if (IsAway(PathFromShell(path))) {
    return std::nullopt;
  }
  const base::FilePath named = PathFromShell(path);
  const base::FilePath file = std::ranges::contains(files, named) && !MediaType(path).empty() ? named : Allowed(folders, path);
  constexpr size_t kMost = 100 * 1024 * 1024;
  return file.empty() ? std::nullopt : base::ReadFileToBytesWithMaxSize(file, kMost);
}

scoped_refptr<base::RefCountedMemory> Png(const SkBitmap& bitmap) {
  std::optional<std::vector<uint8_t>> bytes = gfx::PNGCodec::FastEncodeBGRASkBitmap(bitmap, /*discard_transparency=*/false);
  return bytes ? base::MakeRefCounted<base::RefCountedBytes>(std::move(*bytes)) : nullptr;
}

using ThumbnailCallback = base::OnceCallback<void(scoped_refptr<base::RefCountedMemory>)>;

void Shrink(int size, ThumbnailCallback done, std::optional<std::vector<uint8_t>> bytes) {
  if (!bytes || bytes->empty()) {
    std::move(done).Run(nullptr);
    return;
  }
  // In a process of its own, as any picture from the web. It halves what it drew until that fits: here to between one and two
  // times `size` for a square one.
  static base::NoDestructor<data_decoder::DataDecoder> decoder;
  const uint64_t most = 4 * uint64_t{4} * size * size;
  data_decoder::DecodeImage(decoder.get(), *bytes, data_decoder::mojom::ImageCodec::kDefault, /*shrink_to_fit=*/true, most, gfx::Size(),
                            base::BindOnce(
                                [](ThumbnailCallback done, const SkBitmap& bitmap) {
                                  if (bitmap.drawsNothing()) {
                                    std::move(done).Run(nullptr);
                                    return;
                                  }
                                  base::ThreadPool::PostTaskAndReplyWithResult(FROM_HERE, {base::TaskPriority::USER_VISIBLE},
                                                                               base::BindOnce(&Png, bitmap), std::move(done));
                                },
                                std::move(done)));
}

class MediaFactory : public network::SelfDeletingURLLoaderFactory {
 public:
  MediaFactory(mojo::PendingReceiver<network::mojom::URLLoaderFactory> receiver, base::SelfDeletingPassKey key)
      : network::SelfDeletingURLLoaderFactory(std::move(receiver), key) {}
  MediaFactory(const MediaFactory&) = delete;
  MediaFactory& operator=(const MediaFactory&) = delete;

 private:
  ~MediaFactory() override = default;

  void CreateLoaderAndStart(mojo::PendingReceiver<network::mojom::URLLoader> loader, int32_t request_id, uint32_t options,
                            const network::ResourceRequest& request, mojo::PendingRemote<network::mojom::URLLoaderClient> client,
                            const net::MutableNetworkTrafficAnnotationTag& traffic_annotation) override {
    const std::optional<MediaAddress> asked = ReadMedia(request.url.spec(), "cra-media:file");
    if (!asked || request.method != "GET") {
      Refuse(std::move(client));
      return;
    }
    base::ThreadPool::PostTaskAndReplyWithResult(
        FROM_HERE, {base::MayBlock(), base::TaskPriority::USER_VISIBLE}, base::BindOnce(&Allowed, Folders(), asked->path),
        base::BindOnce(
            [](mojo::PendingReceiver<network::mojom::URLLoader> loader, network::ResourceRequest request,
               mojo::PendingRemote<network::mojom::URLLoaderClient> client, const base::FilePath& file) {
              if (file.empty()) {
                Refuse(std::move(client));
                return;
              }
              request.url = net::FilePathToFileURL(file);
              content::CreateFileURLLoaderBypassingSecurityChecks(
                  request, std::move(loader), std::move(client), /*observer=*/nullptr, /*allow_directory_listing=*/false,
                  net::HttpResponseHeaders::Builder(net::HttpVersion(1, 1), "200 OK")
                      .AddHeader("Content-Type", MediaType(PathToShell(file)))
                      .Build());
            },
            std::move(loader), request, std::move(client)));
  }

  static void Refuse(mojo::PendingRemote<network::mojom::URLLoaderClient> client) {
    mojo::Remote<network::mojom::URLLoaderClient>(std::move(client))->OnComplete(network::URLLoaderCompletionStatus(net::ERR_ACCESS_DENIED));
  }
};

}  // namespace

bool RunMedia(const base::DictValue& run) {
  const bool files = *run.FindString("do") == "mediaFiles";
  if (!files && *run.FindString("do") != "mediaFolders") {
    return false;
  }
  std::vector<base::FilePath>& list = files ? Files() : Folders();
  list.clear();
  const std::string* text = run.FindString("text");
  if (const std::optional<base::ListValue> folders = text ? base::JSONReader::ReadList(*text, base::JSON_PARSE_RFC) : std::nullopt) {
    for (const base::Value& folder : *folders) {
      if (folder.is_string() && !folder.GetString().empty()) {
        list.push_back(PathFromShell(folder.GetString()));
      }
    }
  }
  return true;
}

void MediaThumbnail(const std::string& address, ThumbnailCallback done) {
  const std::optional<MediaAddress> asked = ReadMedia(address, "media/thumb.png");
  if (!asked) {
    std::move(done).Run(nullptr);
    return;
  }
  base::ThreadPool::PostTaskAndReplyWithResult(FROM_HERE, {base::MayBlock(), base::TaskPriority::USER_VISIBLE},
                                               base::BindOnce(&ReadPicture, Folders(), Files(), asked->path),
                                               base::BindOnce(&Shrink, asked->size, std::move(done)));
}

void AddMediaFactory(const std::optional<url::Origin>& document,
                     std::map<std::string, mojo::PendingRemote<network::mojom::URLLoaderFactory>>* factories) {
  if (!document || document->opaque() || !document->IsSameOriginWith(GURL(kInterfaceURL))) {
    return;
  }
  mojo::PendingRemote<network::mojom::URLLoaderFactory> remote;
  base::MakeSelfDeleting<MediaFactory>(remote.InitWithNewPipeAndPassReceiver());
  factories->emplace(kMediaScheme, std::move(remote));
}

}  // namespace cra_desktop
