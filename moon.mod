// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "wuxiaomuer/moonbit-diff"

version = "0.1.0"

readme = "README.mbt.md"

repository = "https://github.com/WuXiaoMuer/moonbit-diff"

license = "Apache-2.0"

keywords = [ "diff", "text", "cli", "tool" ]

preferred_target = "native"

description = "A line and word diff toolkit and CLI written in MoonBit."

import {
  "moonbitlang/x@0.5.10",
}
