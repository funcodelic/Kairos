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
Goal: Flesh out GoalDetail view to show the Goal's title and detail above
    and blow an add button one the left an Edit button on the right in an HStack
    to toggle GoalDetail in and out of EditMode (the button transitions to Done)
    and allow users to:
    - Put MilestoneRow into Edit mode as well so the user can motifiy it's title and detail strings inline
    - Delete a Milestone quickly with the trash button or delete button
    - Reorder Milestones in the list within the goal
    - Put the view back into non edit mode by tapping Done
        - This commits the reordering of milestones in the data model
        - This hides the trash and reorder buttons in MilestoneRow
        - Trashing a milestone deletes it from the owning Goal, the store
        - The Goal's text field for the title goes back to a Text to just show it, unless we can get away with a text field always and just hide the boundaries, taht will suffice too
        - The Goal's detail string text field goes into "show only" non-edit mode, or we transition to a text, whichever works
    
Scope:
Now that we have the base list of Goals in place, we are going to focus on the detail.
The only view classes we will be touching are GoalDetail and MilestoneRow.
We need a Text and a TextField for the Goal's title, and an if statement on editMode to determine which to show, as well as an Add filled circule button, colored blue, the theme color of Milestone (the theme color of Goal is purple), and let the user add new Milestones when GoalDetail is in edit mode, on the left below the Goals title and detail views, and then over on the right inline horizontally with the add milestone button is the Edit/Done button which puts the GoalDetail view into and out of edit mode.
For Milestones we have Milestone Rows, which has a text on the right showing the Milestone order number, and to the right of that the title of the milestone. Below that we will show the detail of the milestone. When the user taps Edit and puts GoalDetail into editMode, the rows will reveal a trash button for editing, and a reorder button for reordering.

So for Goal we are focused on the title and detail strings, setting those.
For Milestone we need to focuse on title and detail strins, setting those.
But no data model changesa are necessary.
For GoalDetail, we are adding the Goal's title and detail, an add milestone button and edit/done button, and below that a list of MilestoneRows, which are the main targets of edting

Design:
The Goal Detail has a view for doing 4 things above, designed in this simple fashion:
- An HStack at the top holding either the Text showing the title or a TextField to edit the title, and to the right the Edit button to put the GoalDetail view into edit mode and take it back out tapping Done. This also allows for the deletion, in-line editing of the Milestones in their MilestoneRow views below, and also reordering of those MilestoneRows, which is then disabled (the reorder and delete buttons on the right of the row disappear).
- A TextArea below that maybe nested in an outer VStack to keep the HStack with the title and edit button and the more elaborate/spacious text field for defining the Goal's detail text description grouped together.
- The List of MilestoneRow vies below. MilestoneRows contain the Goal's respective Milestones
- An "Add Milestone" circular plus button, filled and colored blue
- An Edit button 

# Milestone

# MilestoneRow
Go with this simple design:
VStack(spacing: 20) {
    HStack(spacing: 12) {  
        Text("milestone.orderNumber")
        Spacer()
        TextField() // for milestone.title
    }
    
    TextArea() // formilestone.detail
    
}//end VStack

