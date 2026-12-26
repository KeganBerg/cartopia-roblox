--!nocheck
-- The Sundown Badlands' gold nuggets, pictured as Mango Key's seashells are (islandshells.luau with
-- SET=nuggets): build/desertnuggets-*.
local process = require("@lune/process")
process.env.SET = "nuggets"
require("./islandshells")
return nil
