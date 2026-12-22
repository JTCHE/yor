/// The public half of the key releases are signed with (docs/desktop-updates.md), 32 bytes in base64, from
/// `scripts/update-key.sh make`. Empty: this build can check no signature, so it installs no update, and only says that one is out.
let updateKey = ""
