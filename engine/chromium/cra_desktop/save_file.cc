#include "cra_desktop/save_file.h"

#include <utility>

#include "base/files/file_util.h"
#include "base/files/important_file_writer.h"
#include "base/functional/bind.h"
#include "base/logging.h"
#include "base/memory/weak_ptr.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/thread_pool.h"
#include "chrome/browser/platform_util.h"
#include "chrome/browser/profiles/profile.h"
#include "ui/shell_dialogs/select_file_dialog.h"
#include "ui/shell_dialogs/select_file_policy.h"
#include "ui/shell_dialogs/selected_file_info.h"

namespace cra_desktop {
namespace {

// Lives until the dialog has its answer.
class Saving : public ui::SelectFileDialog::Listener {
 public:
  // `folder`: where to start, and nothing remembers it; none: where the last one went.
  Saving(Profile* profile, gfx::NativeWindow over, const std::string& name, std::string text, bool reveal, const std::string& title = "",
         const base::FilePath& folder = base::FilePath(), base::OnceCallback<void(bool)> done = {})
      : profile_(profile->GetWeakPtr()), text_(std::move(text)), reveal_(reveal), remembers_(folder.empty()), done_(std::move(done)), dialog_(ui::SelectFileDialog::Create(this, nullptr)) {
    if (!dialog_) {
      LOG(WARNING) << "Cra: no dialog to save a file with";
      delete this;
      return;
    }
    // Where the last one went, as macOS's panel does; the home folder at first.
    const base::FilePath last = profile->last_selected_directory();
    const base::FilePath file = (!folder.empty() ? folder : last.empty() ? base::GetHomeDir() : last).Append(base::FilePath::FromUTF8Unsafe(name));
    base::FilePath::StringType extension = file.Extension();
    if (!extension.empty()) {
      extension.erase(0, 1);
    }
    ui::SelectFileDialog::FileTypeInfo types({extension});
    dialog_->SelectFile(ui::SelectFileDialog::SELECT_SAVEAS_FILE, base::UTF8ToUTF16(title), file, &types, 1, extension, over);
  }
  Saving(const Saving&) = delete;
  Saving& operator=(const Saving&) = delete;

  void FileSelected(const ui::SelectedFileInfo& file, int index) override {
    const base::FilePath path = file.path();
    if (profile_ && remembers_) {
      profile_->set_last_selected_directory(path.DirName());
    }
    base::ThreadPool::PostTaskAndReplyWithResult(
        FROM_HERE, {base::MayBlock(), base::TaskShutdownBehavior::BLOCK_SHUTDOWN},
        base::BindOnce([](const base::FilePath& path, const std::string& text) { return base::ImportantFileWriter::WriteFileAtomically(path, text); }, path, std::move(text_)),
        base::BindOnce(
            [](base::WeakPtr<Profile> profile, const base::FilePath& path, bool reveal, base::OnceCallback<void(bool)> done, bool written) {
              if (done) {
                std::move(done).Run(written);
              }
              if (!written) {
                LOG(WARNING) << "Cra: the file could not be saved";
              } else if (reveal && profile) {
                platform_util::ShowItemInFolder(profile.get(), path);
              }
            },
            profile_, path, reveal_, std::move(done_)));
    delete this;
  }
  void FileSelectionCanceled() override { delete this; }

 private:
  ~Saving() override {
    if (dialog_) {
      dialog_->ListenerDestroyed();
    }
  }

  base::WeakPtr<Profile> profile_;
  std::string text_;
  const bool reveal_;
  const bool remembers_;
  base::OnceCallback<void(bool)> done_;
  scoped_refptr<ui::SelectFileDialog> dialog_;
};

class Picking : public ui::SelectFileDialog::Listener {
 public:
  Picking(ui::SelectFileDialog::Type type, Profile* profile, gfx::NativeWindow over, const std::string& title, base::OnceCallback<void(const base::FilePath&)> picked)
      : type_(type), profile_(profile->GetWeakPtr()), picked_(std::move(picked)), dialog_(ui::SelectFileDialog::Create(this, nullptr)) {
    if (!dialog_) {
      LOG(WARNING) << "Cra: no dialog to pick a file or folder with";
      delete this;
      return;
    }
    const base::FilePath last = profile->last_selected_directory();
    dialog_->SelectFile(type_, base::UTF8ToUTF16(title), last.empty() ? base::GetHomeDir() : last, nullptr, 0,
                        base::FilePath::StringType(), over);
  }
  Picking(const Picking&) = delete;
  Picking& operator=(const Picking&) = delete;

  void FileSelected(const ui::SelectedFileInfo& file, int index) override {
    if (profile_) {
      profile_->set_last_selected_directory(type_ == ui::SelectFileDialog::SELECT_FOLDER ? file.path() : file.path().DirName());
    }
    std::move(picked_).Run(file.path());
    delete this;
  }
  void FileSelectionCanceled() override { delete this; }

 private:
  ~Picking() override {
    if (dialog_) {
      dialog_->ListenerDestroyed();
    }
  }

  const ui::SelectFileDialog::Type type_;
  base::WeakPtr<Profile> profile_;
  base::OnceCallback<void(const base::FilePath&)> picked_;
  scoped_refptr<ui::SelectFileDialog> dialog_;
};

}  // namespace

void PickFolder(Profile* profile, gfx::NativeWindow over, const std::string& title, base::OnceCallback<void(const base::FilePath&)> picked) {
  new Picking(ui::SelectFileDialog::SELECT_FOLDER, profile, over, title, std::move(picked));
}

void PickFile(Profile* profile, gfx::NativeWindow over, base::OnceCallback<void(const base::FilePath&)> picked) {
  new Picking(ui::SelectFileDialog::SELECT_OPEN_FILE, profile, over, std::string(), std::move(picked));
}

void SaveFile(Profile* profile, gfx::NativeWindow over, const std::string& name, std::string text, bool reveal) {
  new Saving(profile, over, name, std::move(text), reveal);
}

void SaveBytes(Profile* profile, gfx::NativeWindow over, const std::string& title, const base::FilePath& folder, const std::string& name, std::string bytes,
               base::OnceCallback<void(bool)> done) {
  new Saving(profile, over, name, std::move(bytes), /*reveal=*/false, title, folder, std::move(done));
}

}  // namespace cra_desktop
