--!nocheck
-- Snowcrest Peaks' snow globes, pictured as Mango Key's seashells are (islandshells.luau with
-- SET=globes): build/snowglobes-*.
local process = require("@lune/process")
process.env.SET = "globes"
require("./islandshells")
return nil
