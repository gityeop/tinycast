# Launcher widgets

Run **Manage Oncast Widgets** or open Settings → Widgets.
Each of the two rows holds up to four cards. Search the list by English or Korean name.
Add fills the shorter row first. A lone populated row stays at the top in both views. Drag a card
to reveal the second drop target. With no cards, Settings shows one add target.
**Toggle Launcher Widgets** keeps both order and widths when hidden. Assign
aliases and shortcuts in the Widgets pane. Disabled features leave their saved slots intact.
Remove a saved card from the preview if you no longer want its slot.

## Invariants

- Widgets stay outside the launcher's result index. The first result keeps its default action.
- The rows stay visible throughout launcher search, including IME composition. Editing
  returns focus to results. Composing text and inline fields keep their own keys.
- Cards show content directly. VoiceOver, the actions panel and Settings keep each card's name.
- Each row in search and preview has 12 units. After gaps, cards fill the available width.
  Adding or removing resets the row to equal widths. Two cards can split 1:2 or 1:3 and
  three can split 2:1:1 or 3:4:5. One card uses the full width. Four start at quarters and can
  resize in twelfths, ranging from a sixth to a third each.
- The saved layout contains only IDs and widths. Calendar, Notes, Quicklinks, AI and Extensions
  keep their own enablement and permission checks. The layout grants no access.
- Loading a row with retired cards removes their slots and fits the remaining cards
  to the nearest supported widths in their original order.

## Loading

Cards wait 150 ms before showing layout-specific placeholders. Their brightness pulses
in a wave from left to right, row by row. The wave pauses while hidden and stays still
with Reduce Motion. Content resolves in place over 240 ms (a 120 ms fade with Reduce Motion).

## Controls

From the first result press ↑ to enter the bottom row. In compact mode press ↓ to enter
the top row. Use ← and → within the row and ↑ and ↓ to move between rows at the
current card's horizontal center. Press ↓ from the last row to enter results. Esc closes the launcher from any focused card.
Click or press Return to act and use right-click or ⌘K for other actions.
⌘1 through ⌘0 target the selected card's visible items. Add Option to count across both rows.
On a selected multi-page card, Tab advances and Shift-Tab goes back. The hint appears
in the action bar or beside compact search. ⇧⌘↑ and ⇧⌘↓ still work. Space toggles playback.
Swipe left or click the right half of the dot strip to advance. Swipe right or click
the left half to go back.
Horizontal scrolling works too. Next always slides left,
including last to first. Previous always slides right. Reduce Motion skips the slide.
Move with ⌥⌘← or ⌥⌘→ and resize with ⌘− or ⌘+. Use ⌃X to remove a card and ⇧⌘, for settings.
Drag a card to reorder it or drop it into the other row. Dropping onto a full row
swaps the two cards in place. In search and Settings the card follows the pointer while other
cards make room. A dashed outline marks the destination. Releasing outside the grid
cancels the move, except over the selected card’s controls in Settings, which removes the card.
With two to four cards, drag the bottom-right corner or the gap between two cards.
Settings shows the curved grip on hover. In search it appears only while resizing.
Dragging and keyboard resizing both keep the
card’s left edge fixed. The next card on the right takes or gives width first. Once
it reaches its limit, the next card to its right handles the remainder. The edge stops
when the card or the rest of the row reaches its limit. To resize the last card, drag
the gap on its left or use the shortcuts on the preceding card. A boundary with no room
to move has no handle. Both search and Settings follow the pointer continuously. Card contents
blend between adjacent widths in proportion to the handle position. On release
the cards settle at the nearest step.
Reduce Motion skips the fade and spring.
In the preview, click a card to select it. The row below shows its name, Remove and
any card-specific settings. Use the shortcuts above or right-click a card to move
or resize it. Tab switches between cards and choices, Delete removes a selected card,
and Return or Space toggles a choice. ⌘↓ expands compact search directly.

## Sources

- Agenda and Up Next use Oncast Calendar's upcoming events. Notes and conversations open
  local records. Quicklinks excludes disabled entries and entries hidden from root search.
- Local Time uses system formatting with a clock face at half width or larger. Focus Timer
  is a local 25-minute countdown. Narrow cards stack playback controls under the track.
  Wider weather cards add hourly readings, and lists add columns as they grow.
- Playback sends system media controls. Track text comes from Music and Spotify playback
  notifications while Oncast is running. System audio controls also work without track text.
- City Forecast sends the entered city to Open-Meteo geocoding and its returned coordinates
  to the forecast endpoint. Data is held in memory for 15 minutes. Times use the Mac's zone.
- System refreshes every three seconds while visible. CPU is busy time between samples.
  RAM counts active, wired and compressed pages. Battery and free disk space use macOS readings.
  At 5 of 12 units or wider, all four gauges share one row without page dots in compact
  and expanded search. Narrower cards page between CPU and RAM, then Battery and Disk used.
  Disk used subtracts space available for important usage (including reclaimable space)
  from the startup volume's capacity. Hover for used, total and free space in decimal GB.
  A dash marks a missing reading. Return opens Activity Monitor.
- World Clock shows two to four time zones. Choose cities under Settings → Widgets.
  A signed day offset marks a different calendar day. Select a city to copy its time.
- Countdown lists up to twelve named dates in date order. Edit them under Settings → Widgets.
  Counts use local calendar days. Select an entry to copy its name and day count.
- Recent Files combines Spotlight results for documents opened in the last 30 days under
  your home folder (excluding Library) with optional Downloads entries by date added.
  Turn on Include Downloads in Settings → Widgets to request access on this Mac.
  Return opens the first file on the page. ⌘K offers Reveal in Finder and Copy Path per file.
- AI Limits checks Claude Code and Codex sign-in independently of the AI chat switches.
  Adding this card lets each local CLI check its own account and remaining quota. Oncast
  runs Claude Code's `auth status` and structured `get_usage` with `skip_behaviors` and
  asks a short-lived Codex app-server for its account and limits. Neither sends a prompt.
  At quarter width, page between providers. Wider cards share a row for each period.
  The fill and percentage show remaining quota. Hover a reading for its reset time.
  Wide columns show the time inline. A metered Claude plan with weekly usage and an
  idle five-hour window shows a full bar until the first message starts the clock.
  Unreported values use a dash.
  Refresh via ⌘K or leave the row visible for a five-minute refresh.

## Orca Bots

Orca Bots shows up to one bot per width unit from this Mac and paired Orca servers.
Bots awaiting a decision come first, newest request first. Their orange borders pulse as they hop.
Bots with a working agent float with a rotating teal border. Idle bots fill remaining
slots with muted colors and a slow breathing motion. Reduce Motion keeps the static
borders and muted colors. Hidden cards stop animating.

← and → move between bots, continuing to the neighboring card at either end.
The focused avatar sits slightly higher and larger, with a short accent line under
its bold name. These cues remain visible with Reduce Motion enabled.
Click or press Return to open the bot’s chat in the local Orca app. Its
`orca://bot/<id>` links resolve local and paired bots by ID. The original
`orca-needs-you` layout key preserves the card's position and width.

Snoozed requests do not count toward decisions.
They return on the first refresh at or after the snooze deadline if still pending.
Pending requests sort by update time across Macs. Other bots alternate between
hosts within each activity group. Each peer has its own five-second query budget.
A missed poll keeps the last result for one refresh before the peer drops out.

The card reads JSON from the local Orca CLI every 20 seconds while visible
in search or the Settings preview. Each CLI process has its own 10-second deadline.
Local reads and paired-host discovery retry independently after 1, 2, 4, 8, 16, then
20 seconds while visible. Reopening after a local failure immediately checks again.
A failed peer does not remove local bots. The card uses `ORCA_CLI_COMMAND` when set, otherwise
`orca` on PATH, including the standard macOS installation directories. Oncast reads
bot identity and timestamps from inbox entries. It uses workspace activity only to
identify working bots on each host.

For avatars, Oncast matches local CLI IDs to the ID and picture settings in
`~/.orca/bots/*/bot.json`. It reads mascot images from the installed Orca app at
runtime and uploaded images from the bot's own `avatar.png`. It uses the name-based
robot if no image is available. For paired bots, the installed Orca runtime client's
read-only `bots.list` supplies the mascot code and background color by ID. The regular
CLI roster omits those fields. Missing images do not hide a bot or assign an unrelated
mascot. No Orca assets are included in Oncast.

## Extensions

Declare a `widgets` array in package.json with a unique name, title, description and optional
preferences and interval. Ship prebuilt CommonJS in `widgets/<name>.js`. Configure preferences
in Settings → Extensions. Widget-only packages install without command rows.

```jsx
import { Widget, ActionPanel, Action } from "@raycast/api";
export default function Pulse() {
  return <Widget.Status isLoading={false} title="Build ready" subtitle="Workspace"
    actions={<ActionPanel><Action.OpenInBrowser title="Visit build" url="https://example.org/" /></ActionPanel>} />;
}
```

The host supports Status, List, Stats, Gauges, Charts, Timer, Media and EmptyState, with
action panels and identifiable item actions. The renderer uses Oncast typography and spacing.
It omits custom artwork, some styling and advanced chart options. A widget is a single screen.
While mounted, a declared interval follows the command refresh floor of one minute.
The scoped runtime stops when neither the launcher nor the settings preview needs it.
See the [SDK reference](https://developers.raycast.com/api-reference/widget) for the component shapes.
