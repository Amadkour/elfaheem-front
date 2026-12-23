# sr-teacher-home (X3, X5, X11 front, X12)

**D-2867 (X12 + X5).** The home library has no link to the book store (it stays in More). Row 1 of `StudentShelfCard`
always ends with a labelled place «كتاب جديد» (`onAddBook`), which opens the new-item form
(`StoreItemEditorPage(item: null)`, behind `store.manage` and `shelf.storeEnabled`). The add places (course and book)
are exactly a book's size: lying, a cover's width and height (the fit reserves a cover for them), upright, a spine's
width and the median spine height; the label is horizontal on a cover-sized place, turned on a spine. The student's
unlabelled browse place has the same size. The cabinet page's head button «متجر الكتب» became «كتاب جديد».

**D-2868 (X3).** A cover in My courses opens the course; the old side panel is «نظرة سريعة», the first entry of the
cover's ⋮ menu.

**D-2869 (X11, front).** The teacher home has no transfers row, no chip count and no `TeacherTransfersScreen` entry
(the payout row stays). `TeacherTransfersScreen` for a non-admin is the seat inbox alone, titled «طلبات المقاعد», and
loads no transfers (the transfers tab code stays behind `_TransfersView.showTransfers`, false). The to-do action
`transfers` still routes to this page (now seats only); the server stops emitting it.
