# Glossary

**Flask**: a container holding a vertical stack of Layers, up to its capacity.

**Layer**: one unit of fluid of a single Color inside a Flask.

**Hidden Layer**: a Layer whose Color the player can't see yet; shown as "?". Never starts as the top Layer of its Flask. Revealed once it becomes the top Layer, moves in a Pour, or its Flask becomes a Completed Flask; stays revealed through Undo, hidden again by Restart.
_Avoid_: hidden color, mystery layer

**Color**: a fluid color. At most 12 distinct Colors exist in the game.

**Pour**: a player move from a source Flask to a target Flask. Moves all contiguous same-Color top Layers of the source that fit into the target.

**Undo**: a player action that reverses the last Pour, including any seal it caused. Revealed Hidden Layers stay revealed.

**Restart**: a player action that returns the Level to its initial arrangement and Goal Queue: every Pour is dropped (nothing left to Undo) and every Hidden Layer is hidden again.

**Level**: one puzzle instance: an initial arrangement of Flasks plus a Goal Queue. Identified by its Level Number; Level N is identical on every device running the same version of the game; an update may change it.

**Level Number**: the player's progress counter; also determines the Level's content.

**Level Jump**: setting the Level Number directly, a hidden tester tool behind a PIN. Starts that Level fresh and replaces the player's progress.
_Avoid_: level select, cheat

**Goal Queue**: ordered list of Colors shown at the top of the screen; the player must complete a Flask of the first Color in the queue next.
_Avoid_: target list, objectives
A Color may appear in the Goal Queue more than once. Only the next 4 entries are shown.

**Completed Flask**: a full Flask of a single Color. When its Color is at the head of the Goal Queue it is sealed and removed from the board, and the queue advances. A Completed Flask of another Color stays on the board until its Color reaches the head.

**Solved**: a Level whose Goal Queue is empty.

**Dead End**: a state from which the Level can no longer be Solved, judged by the real Colors, including those of Hidden Layers, and by the Level's Obstacles, including those still to strike. Being stuck while an Obstacle is active is a Dead End: Pours are the only clock, so nothing thaws on its own. Not a loss; the player can Undo or Restart.

**Forced Guess**: a state where no Pour is sure to avoid a Dead End given only what the player can see; any choice depends on the Colors of Hidden Layers. Allowed: a Level only promises to be solvable with full knowledge.

**Breather**: a Level deliberately easier than the Levels around it; a rest in the ramp of difficulty.

**Obstacle**: a restriction or disturbance that strikes mid-Level, right after a Pour fixed by the Level, and stays active for a number of Pours. Its kind and target (a Flask or a Color, if any) are fixed by the Level and shown from the start. At most one kind of Obstacle per Level, and at most one active at a time. Never makes a Level unsolvable with full knowledge. Never reveals or hides a Layer. Its state follows from the Pours made, so Undo rewinds it.
_Avoid_: hazard, trap, blocker

**Countdown**: the number of Pours left until an Obstacle strikes, then, once it is active, until it is released. Shown on the Obstacle's target; the last Pour before a strike is the warning.

**Cancelled Obstacle**: an Obstacle whose target has left the board for good before or while it is active; it no longer strikes or restricts.

**Frozen Flask**: an Obstacle; one Flask is frozen for a number of Pours: no Pour may go out of it or into it. A frozen Completed Flask still seals when its Color reaches the head of the Goal Queue, which cancels the Obstacle; a frozen Flask that is merely empty stays frozen.

**Frozen Color**: an Obstacle; one Color is frozen for a number of Pours: no Pour may move a Layer of that Color. Its Layers buried under other Colors restrict nothing. A Completed Flask of that Color still seals when its Color reaches the head of the Goal Queue; the Obstacle is cancelled once no Layer of the Color is left on the board.

**Shuffle**: an Obstacle; Flasks swap places on the board, keeping their Layers. Changes only positions, never contents, so a Flask stays the same Flask wherever it stands. Has no target and no active span: it strikes once and the new positions stay. Undo across the strike moves the Flasks back.
