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

**Goal Queue**: ordered list of Colors shown at the top of the screen; the player must complete a Flask of the first Color in the queue next.
_Avoid_: target list, objectives
A Color may appear in the Goal Queue more than once. Only the next 4 entries are shown.

**Completed Flask**: a full Flask of a single Color. When its Color is at the head of the Goal Queue it is sealed and removed from the board, and the queue advances. A Completed Flask of another Color stays on the board until its Color reaches the head.

**Solved**: a Level whose Goal Queue is empty.

**Dead End**: a state from which the Level can no longer be Solved, judged by the real Colors, including those of Hidden Layers. Not a loss; the player can Undo or Restart.

**Forced Guess**: a state where no Pour is sure to avoid a Dead End given only what the player can see; any choice depends on the Colors of Hidden Layers. Allowed: a Level only promises to be solvable with full knowledge.

**Breather**: a Level deliberately easier than the Levels around it; a rest in the ramp of difficulty.

**Obstacle**: a restriction or disturbance that strikes mid-Level at a Pour fixed by the Level. At most one kind of Obstacle per Level. Never makes a Level unsolvable with full knowledge. Its state follows from the Pours made, so Undo rewinds it.
_Avoid_: hazard, trap, blocker

**Frozen Flask**: an Obstacle; one Flask is frozen for a number of Pours.

**Frozen Color**: an Obstacle; one Color is frozen for a number of Pours.

**Shuffle**: an Obstacle; Flasks swap places on the board, keeping their Layers. Changes only positions, never contents.
