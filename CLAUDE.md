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
Goal: Flesh out MilestoneDetail to make it a list of Sections

New Steps will be added to the selected Milestone with a similar
HStack layout below the GoalDetail Goal title and detail fields:
1) An add button that is disabled and gray when MilestoneDetailView is not in edit mode
    and is Orange and filled when in edit mode, to add new Step sections with no rows
2) A Spacer()
3) An Edit/Done button to put the MilestoneDetailView into and out of edit mode

# StepSectionHeaderView
The Sections are StepSectionHeaderViews with the following laid out horizontally:
1) If in editing mode, a reorder 3 lines image to reorder the Step/Section among steps
2) If in editing mode, an filled Add circle colored Red for adding new Tasks in the Step
3) The order number of the Step, always shown
4) Either the Text showing the Step detail, or a TextField to edit it in editing mode
5) In Edit mode, a trash button to delete the Step (and its TaskItems by cascading)


# TaskItemRow
The row for Tasks works just like MilestoneRow

1) If in edit mode, it shows 3 line ssytem image for reordering
2) It displays the task item order number in a text always, plus 1
3) It shows Text for the Task detail string, or a TextField
when MilestoneDetailView is in editing mode, and the orderNumber is updated when dragged
4) It shows a trash button in edit mode to delete the TaskItem



