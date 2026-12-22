# Quaternius CC0 character rig (used by T08 hero visuals)

Source assets (all CC0 1.0, by Quaternius):

- Universal Animation Library (Standard) - https://opengameart.org/content/universal-animation-library
  - `AnimationLibrary.glb` (unmodified; contains the rigged mannequin body + 46 clips such as Idle, Jog_Fwd, Sprint, Jump, Roll, Punch_Jab, Punch_Cross, Sword_Attack, Spell_Simple_Shoot, Death01).
  - Licence notice: `LICENSE-ANIMATIONS.txt`.
- Universal Base Characters (Standard) - https://quaternius.itch.io/universal-base-characters (product page: https://quaternius.com/packs/universalbasecharacters.html)
  - Licence notice: `LICENSE-CHARACTERS.txt` (CC0 1.0).

Files were fetched via the public mirror in EVEngine/EVEngine (examples/character-motion-lab/assets/quaternius);
only `AnimationLibrary.glb` and the two licence notices are kept in this repo. The T08 hero designs are built on the
mannequin body from AnimationLibrary.glb; costume parts are self-made primitive meshes attached with BoneAttachment3D.
