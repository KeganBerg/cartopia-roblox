--!nocheck
-- What Blackgull's inmates hid, pictured as Mango Key's seashells are (islandshells.luau with
-- SET=stashes): build/prisonstashes-*.
local process = require("@lune/process")
process.env.SET = "stashes"
require("./islandshells")
return nil
