# Kairos — Progress Module Directive

## Product context

Kairos is a macOS app (my daily driver is a 2020 13″ M1 MacBook Pro) for setting and achieving goals. Tracking progress and productivity is meant to give a felt sense of forward motion — hence the name. I'm currently building only the **Progress** module; the Pomodoro/productivity side exists in the codebase but is out of scope for now.

## Stack

Swift, SwiftUI for UI, SwiftData for the model layer (object graph + persistence). macOS target only — do not add iOS-conditional code or assume UIKit.

## Data model (settled — do not redesign)

Four-tier hierarchy, single rooted tree, strict containment:

`Goal → Milestone → Step → TaskItem`

- **Goal** and **Milestone**: `title` (String), `detail` (String), `creationDate`, `dueDate?`, `isComplete`, `completionDate?`.
- **Step** and **TaskItem**: `detail` only (no title), `creationDate`, `completionDate?`.
- Relationships use `@Relationship(deleteRule: .cascade, inverse:)` on the parent's collection; the child holds an optional back-pointer to its parent. Cascade chains down the whole tree.
- The leaf (`TaskItem`) is named `TaskItem`, **not** `Task`, to avoid shadowing Swift Concurrency's `Task`. Do not rename it.
- There is no `threads` field and no sideways tagging layer — the tree is the only organizing dimension. Don't reintroduce one.

## Validation constraints

- `title`: hard limit 40 characters — stop accepting input at the limit, no typing past it. No counter or warning needed.
- `detail`: hard limit 100 characters, same hard-stop behavior.

## UI layout — left pane (sidebar)

`NavigationSplitView`. Left pane is the goals list, built with `List` + `Section`:

- `GoalHeader` view starts as a simple row, then evolves into the **section header**.
- `MilestoneRow` views render as the section's rows, beneath their Goal's header.
- So: each Goal is a Section, its header is `GoalHeader`, its Milestones are the rows.
- Tapping a `MilestoneRow` does **nothing** for now — no selection, no navigation. Just displays.

## UI layout — right pane (detail)

`GoalDetailView`, driven by the selected Goal. For now it only shows the goal's `creationDate`. Later it will own Milestone management — adding Milestones to the Goal here, with richer rows showing Milestone details and drag-to-reorder. Later still it hosts Steps and TaskItems as stacked `Section`s showing the 100-char `detail` strings (this is why Step/TaskItem have no title — the main pane has the horizontal room).

## Creating Goals

The plus button in the toolbar already adds a Goal. On creation, assign `"New Goal"` to the title immediately (no blank-title rows). The user renames it afterward.

## Working style

Build incrementally. Don't scaffold ahead of what's asked — implement the current step, let me verify it builds and runs, then move on. When a decision is genuinely ambiguous, ask rather than guess. Prefer the simplest thing that works over clever abstractions.


## Current Sprint:
# Goal: Flesh out TaskItemDetail
- Show the user the step and the task detail being worked on at the top
- Show the Pomodoro timer view below that, and let the user play/pause the pomodoro while accruing the secondsWorked: Int of TaskItem, which we have to add to the model class.

# Design

# PomodoroTimer
This is the view that holds the timer coundown ring, counting down to 30 minutes.
We could add an onTick() closure to pass it so that every tick lets us add to the task's time, or we could keep track of the time passed in our own variable and add it to the task passed in on exit for greater efficiency, so the valeeus in all the earlier views of the earlier class data model objects, Goal and Milestone and Step, don't all get updated earlier in the navigation stack. I think this is the most efficent way.



# TaskItem
TaskItem needs a new Int variable to accruew the time worked on it, lets call it:
secondsWorked: Int.
Add the helper methods needed for TaskItemRow as extensions methods on TaskItem
- minutesWorkedString (shows 30m, 45m, or 1h 15m for over an hour)
- secondsWorkedString (shows only 13s for under a minute, 14m 3s, for under an hour,
    and 1h 4m 32s for over an hour)
- secondsWorked, the actual value of seconds worked as an Int, to be aggregated later up the chain, but not this sprint!

# TaskItemRow
TaskItemRow needs to display the minutesWorkedString, which returns only minutes,
not seconds, and shows hours, too, if minutes dribble over into hours for the task
30m, 45m for less than an hour
1h0m, 1h15m, 20h2m for anything over an hour

Let's add a Text to the right of the Task's detail for the time, in orange text,
at the end of the HStack


# Scope
Don't get ambitious and mess with Goal, Milestone, or Step. Just focuson the TaskItem,
TaskItemRow, TaskItemDetailView, and PomodoroTimer for this sprint.




