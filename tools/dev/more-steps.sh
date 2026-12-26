# Part of previews.sh: what is opened with the mouse and keys
$F k 1; W=$(busctl --user call org.kde.kglobalaccel /component/plasmashell org.kde.kglobalaccel.Component shortcutNames 2>/dev/null | grep -o 'activate widget [0-9]*' | head -3)
$F m 1400 9 s 100 m 1419 9 s 100 c s 1200; for k in 20 18 19; do $F k $k; done; sleep 1.5; shot spotlight; $F k 1 k 1 s 500
$F m 420 880 s 200 m 413 868 s 400 c s 1800; shot launchpad; $F k 1 s 800
$Q org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt.promptShutDown >/dev/null 2>&1; sleep 2.5; shot logout; $F k 1 s 500
