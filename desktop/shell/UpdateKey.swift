/// The public half of the key releases are signed with (docs/desktop-updates.md), 32 bytes in base64, from
/// `scripts/update-key.sh make`. If it were empty, this build could check no signature: it would install no update, and only say that one is out.
// This fork: empty, so nobody's release installs itself. The person who built it installs the next build.
let updateKey = ""
