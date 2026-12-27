/// A video's subtitles over its Picture in Picture window on Windows and Linux (PictureInPictureCaptions): what the
/// engine runs in the pages and asks them. It can't wait for a page's answer as the Mac's does, so it looks at one kept there.
public enum DesktopPictureCaptions {
    /// Before each document's own scripts, in the world pages don't see. `channel`: a word no page can guess.
    public static func source(channel: String) -> String {
        PictureInPictureCaptionScript.source(channel: channel) + "\n" + """
        (() => {
          const captions = window.__craCaptions;
          if (!captions?.next || captions.keeps) return;
          captions.keeps = true;
          const keep = last => captions.next(last).then(said => { captions.said = JSON.parse(said); keep(captions.said); });
          keep('');
        })();
        """
    }

    /// What the top page says now, for `PictureInPictureCaptions.line`; "" for none.
    public static let said = "window.__craCaptions?.said ?? ''"
    /// How often it is looked at while a video is out.
    public static let interval = 200
}
