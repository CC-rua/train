extends RefCounted
# Compiled tables for exported builds. All coordinates are in sprite pixels.
const poses = {"short_melee":{"idle":[[80,80,-25],[80,80,-25],[80,79,-25],[81,79,-25],[81,79,-25],[80,79,-25],[80,80,-25],[80,80,-25]],
"walk":[[80,78,-25],[81,80,-25],[82,78,-25],[83,77,-25],[84,78,-25],[83,80,-25],[82,78,-25],[81,77,-25]],
"draw":[[66,82,0],[56,75,0],[54,72,35],[57,68,48],[76,74,48],[84,74,-8],[81,79,-28],[80,80,-25]],
"attack":[[80,80,-25],[72,78,-15],[74,73,-5],[92,70,0],[105,69,0],[93,73,-8],[84,78,-18],[80,80,-25]]},"long_melee":{"idle":[[70,81,-38],[70,81,-38],[70,81,-38],[70,80,-38],[70,80,-38],[70,80,-38],[70,81,-38],[70,81,-38]],
"walk":[[72,79,-38],[72,80,-38],[73,80,-38],[73,78,-38],[72,79,-38],[72,80,-38],[71,80,-38],[71,78,-38]],
"draw":[[66,82,0],[61,56,-70],[54,43,-92],[55,46,-90],[73,53,-73],[78,69,-46],[72,83,-34],[70,81,-38]],
"attack":[[70,81,-38],[66,68,-60],[72,53,-100],[83,58,-55],[94,73,-8],[90,87,18],[78,82,-12],[70,81,-38]]},"sidearm":{"idle":[[85,71,25],[85,71,25],[85,70,25],[85,70,25],[85,70,25],[85,71,25],[85,71,25],[85,71,25]],
"walk":[[86,69,25],[86,70,25],[87,69,25],[88,68,25],[88,69,25],[88,70,25],[87,69,25],[86,68,25]],
"draw":[[66,82,0],[56,76,0],[54,73,35],[59,67,32],[74,66,45],[82,68,34],[86,70,22],[85,71,25]],
"aim_in":[[85,71,25],[90,61,15],[97,50,5],[101,43,0]],
"aim_idle":[[101,43,0],[101,43,0],[101,43,0],[101,43,0]],
"fire":[[101,43,0],[96,39,-12],[98,42,-5],[101,43,0]],
"reload":[[85,71,25],[80,67,4],[76,65,-18],[76,65,-18],[76,65,-18],[76,65,-18],[76,65,-18],[76,65,-18],[76,65,-18],[79,66,-6],[83,69,12],[85,71,25]]},"long_gun":{"idle":[[78,67,12],[78,67,12],[78,66,12],[78,66,12],[78,66,12],[78,67,12],[78,67,12],[78,67,12]],
"walk":[[80,65,12],[80,67,12],[80,65,12],[80,64,12],[80,65,12],[80,67,12],[80,65,12],[80,64,12]],
"draw":[[66,82,0],[57,68,-50],[55,61,-67],[55,56,-75],[71,59,-52],[78,62,-15],[79,66,8],[78,67,12]],
"aim_in":[[78,67,12],[78,59,8],[79,51,3],[80,45,0]],
"aim_idle":[[80,45,0],[80,45,0],[80,45,0],[80,45,0]],
"fire":[[80,45,0],[77,43,-5],[79,44,-2],[80,45,0]],
"reload":[[78,67,12],[76,67,0],[74,66,-10],[74,66,-10],[74,66,-10],[74,66,-10],[74,66,-10],[74,66,-10],[74,66,-10],[75,66,-5],[77,67,5],[78,67,12]]}}
const items = {"dagger":{"group":"short_melee","p":[7,6],"q":[],"size":[32,12],"m":[],"l":[],"hit":[13,6,30,6,3],"capacity":0,"reserve":0,"reload_fps":10,"accessory":""},
"short_sword":{"group":"short_melee","p":[7,8],"q":[],"size":[60,16],"m":[],"l":[],"hit":[15,8,58,8,3],"capacity":0,"reserve":0,"reload_fps":10,"accessory":""},
"saber":{"group":"long_melee","p":[8,12],"q":[22,12],"size":[104,20],"m":[],"l":[],"hit":[32,12,102,3,4],"capacity":0,"reserve":0,"reload_fps":10,"accessory":""},
"pole_hammer":{"group":"long_melee","p":[8,18],"q":[22,18],"size":[112,36],"m":[],"l":[],"hit":[100,7,100,28,8],"capacity":0,"reserve":0,"reload_fps":10,"accessory":""},
"flintlock":{"group":"sidearm","p":[9,16],"q":[],"size":[44,24],"m":[43,9],"l":[9,20],"hit":[],"capacity":1,"reserve":18,"reload_fps":10,"accessory":"b89660"},
"pistol":{"group":"sidearm","p":[9,16],"q":[],"size":[32,24],"m":[31,9],"l":[9,20],"hit":[],"capacity":8,"reserve":18,"reload_fps":10,"accessory":"495161"},
"carbine":{"group":"long_gun","p":[25,18],"q":[49,14],"size":[88,28],"m":[87,9],"l":[31,20],"hit":[],"capacity":5,"reserve":18,"reload_fps":10,"accessory":"996845"},
"rifle":{"group":"long_gun","p":[25,18],"q":[49,14],"size":[112,28],"m":[111,9],"l":[31,20],"hit":[],"capacity":6,"reserve":18,"reload_fps":10,"accessory":"bd9452"}}
const events = [["short_melee","draw","3","reveal","partial"],["short_melee","draw","4","reveal","full"],["short_melee","holster","2","hide","weapon"],["short_melee","walk","0","footstep","0"],["short_melee","walk","4","footstep","4"],["short_melee","attack","3","strike_begin","sweep"],["short_melee","attack","4","strike","sweep"],["short_melee","attack","5","strike_end","off"],["long_melee","draw","3","reveal","partial"],["long_melee","draw","4","reveal","full"],["long_melee","holster","2","hide","weapon"],["long_melee","walk","0","footstep","0"],["long_melee","walk","4","footstep","4"],["long_melee","attack","4","strike_begin","sweep"],["long_melee","attack","5","strike","sweep"],["long_melee","attack","6","strike_end","off"],["sidearm","draw","3","reveal","partial"],["sidearm","draw","4","reveal","full"],["sidearm","holster","2","hide","weapon"],["sidearm","walk","0","footstep","0"],["sidearm","walk","4","footstep","4"],["sidearm","fire","0","shot","M"],["sidearm","fire","1","smoke","M"],["sidearm","reload","4","supply","visible"],["sidearm","reload","8","commit","L"],["long_gun","draw","3","reveal","partial"],["long_gun","draw","4","reveal","full"],["long_gun","holster","2","hide","weapon"],["long_gun","walk","0","footstep","0"],["long_gun","walk","4","footstep","4"],["long_gun","fire","0","shot","M"],["long_gun","fire","1","smoke","M"],["long_gun","reload","4","supply","visible"],["long_gun","reload","8","commit","L"]]

