# Agents on Island

**English** · [한국어](README.ko.md)

### Your terminal, one shortcut away.

Open a terminal from your Mac’s menu bar and get straight to work with Codex, Claude Code, or Gemini CLI. Press **Control + Option + Space** or **click the notch** to open your workspace, then tuck it away while your agents keep working.

[![Open the workspace, ask Claude Code a question, and read its reply in the embedded terminal](docs/images/workspace-demo.gif)](docs/images/demos/workspace.mp4)

**[Download](https://github.com/2betforyou/Agents_on_Island/releases/latest)** · [User guide](docs/guide.md)

## Less switching. More doing.

- **A terminal within reach.** Open and collapse it with one shortcut, from whichever app you’re using.
- **Your projects and agents together.** Switch folders and session tabs in the same workspace. Drop files into the terminal to insert their paths.
- **Keep work in sight.** Small menu bar islands show agent activity. Hover to check progress or catch up on requests for input.

![An agent preview expands while its neighbor moves aside](docs/images/hover-demo.gif)

*Hover demo uses sample data.*

## Get started

Requires an **Apple silicon Mac with macOS 14 or later**. Install and sign in to the CLI you want to use. Terminal also works on its own.

1. Download and unzip the latest release.
2. Move **Agents on Island.app** to **Applications** and open it.
3. Press **Control + Option + Space** (⌃⌥Space).
4. Add a folder, then choose **Terminal**, **Codex**, **Claude**, or **Gemini**.

The current download has not been notarized by Apple. If macOS blocks it, attempt to open the app, then choose **System Settings → Privacy & Security → Open Anyway**.

## The controls you’ll use most

| Action | How |
|---|---|
| Open or collapse the workspace | ⌃⌥Space or click the center notch / capsule |
| Check an agent | Hover over its island |
| Open the dashboard | Hover over the center |
| Reach covered menu bar icons | Hold **Option** while collapsed |
| Settings | Click the gear in the workspace |
| Quit | **Settings → About → Quit App**, or the menu bar menu |

Collapsing keeps work running. Quitting ends open terminal and agent processes. **Settings → Agents → Restore sessions on relaunch** reopens saved Codex and Claude conversations.

## When you need more

Use **Temp** in the dashboard to start a chat outside your projects. Find completed work in **Recent Activity**, or open a project’s **Home** tab for its activity heatmap and Git status.

Quota displays show **what’s left**. Collapsed islands show the five-hour limit; hover previews and the workspace also show the weekly limit. Codex refreshes every five minutes. Claude updates when a session opened here reports a new reading. Click the agent icon beside a reading to check its age.

For updates, use **Settings → About → Check for Updates**, then **Download & Install**. Updates are verified and applied on restart. If an agent won’t start, check its CLI installation, sign-in, and path in **Settings → Agents**.

[Full user guide](docs/guide.md) · [Report a bug](https://github.com/2betforyou/Agents_on_Island/issues) · [Privacy](PRIVACY.md#english)

Settings and project activity stay on your Mac. Agents run with their own CLI settings and permissions.

<details>
<summary>Build from source</summary>

Open NotchAgent.xcodeproj in Xcode for a Debug build. Release packaging requires an Apple signing certificate and the update signing key:

    bash Scripts/build.sh
    bash Scripts/test.sh
    bash Scripts/package.sh

See the [user guide](docs/guide.md#build-test-and-package-from-source) for build details and [release instructions](docs/releases) for packaging.

</details>

Previously called NotchAgent. Existing settings carry over. The project license is undecided. See [third-party notices](THIRD-PARTY-NOTICES.md) for dependency licenses.
