# NG Launch (the first one)

**NG Launch is no longer here.** It is now an effect of KWin's and lives, with NG Title Tone, in a repository of its
own: **[kwin-ng](https://github.com/Morzilla/kwin-ng)**. Go there for its sources, how it works and how to build it.
The NG desktop's installer builds it from there (the part `kwin`, "KWin NG"; see [NG.md](../../NG.md#everything-at-once)),
and its options are in Breeze NG's settings, on the pages *Program start* and *Desktop* (`breezengrc`, group
`[Launch]`).

What is in this directory is the first NG Launch, kept as history. The installer no longer installs it, and takes it
away from where it was installed when KWin NG is installed or the part is removed.

## What it was

The pre-screen of a starting program, in place of the icon that bounces by the pointer: a moment after a start, a
window of glass came up where that program's window was last, with the shapes of its content, and went when the
start was over. Wayland only. It was made of three pieces:

- `src/` – `ng-launch`, a program started with the session. The compositor told it which program was starting (the
  protocol Plasma's task manager uses) and it stood on the screen as a layer surface.
- `kwin/` – a script of KWin's that told it where each program's window was, over the session bus (a client cannot
  know on Wayland), and placed the pre-screen there.
- `kwin-effect/` – an effect of KWin's in JavaScript, for the pre-screen to dissolve into the program's window
  without closing and opening animations between the two.

Being another program's surface kept in step from outside, it could not be a window like any other (the real
decoration, moved and resized by the compositor, its drag handed over to the program's window). That is what the
effect inside KWin does.
