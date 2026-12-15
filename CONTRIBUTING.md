# Contributing
Guidelines on how you should contribute to GodotTogether.

## Bug reports and suggestions
To report a bug or suggest something, [open an issue](https://github.com/wolfyxon/godotTogether/issues/).

Make sure to explain everything in great detail!

Instead of saying "button doesn't work", say "when I press this button, nothing happens and I see the following error in the console:"

## Contributing code
You can contribute to the project by directly writing code and then submitting it via pull requests.

### Rules
- [Use separate branches](#branches)
- [Follow the code style](#style)
- [No vibecoding](#ai-generated-code)
- [Test your changes manually and via unit tests](#testing)
- [One pull request per feature/change](#one-pull-request-per-feature)

### Preparation and the process
1. [Fork the repository](https://github.com/Wolfyxon/GodotTogether/fork)
2. `git clone` your fork into the `addons/` folder of a Godot project
3. Create a new branch, for example `my-cool-patch`
4. Do your changes
5. Test them manually and run unit tests
6. `git commit` and `git push origin my-cool-patch` your changes
7. Open a pull request on GitHub
8. Wait for a review

### Branches
You should create a separate git branch for every pull request you want to open.

This way if your PR is rejected, you don't have to do any black magic to revert your rejected changes on your fork.

It also allows you to submit multiple PRs at once, instead of waiting for one to be accepted before you can start working on your next feature.

First **ensure you're on the main branch**!:
```
git switch main
```

To **create and switch to a new branch** use:
```
git checkout -b name-of-your-branch
```

To **view created branches** and **see which branch you're on** use:
```
git branch
```

To **switch to a branch** use:
```
git switch name-of-your-branch
```

To **push your changes** use:
```
git push origin name-of-your-branch
```

### Style
Follow the [official GDScript style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html).
You'll make it out by just looking at the surrounding code.

Extra rules:
- All classes must be prefixed with `GDT` (example: `GDTMenu`) to prevent collisions with user class names
- RPC functions that only run from one side to the other and are not called outside of RPC, should be prefixed with `_s2c_` (server to client) or `_c2s_` (client to server). Examples:
	- `_s2c_auth_successful`
	- `_c2s_receive_join_data`
- All functions must have a return type and all variables and arguments must have a type
	- `func some_function(some_argument: int, another := "default") -> void`
	- `var some_variable := 1`
	- `var aother: String = "hi"`
- Don't add unnecessary comments
- Don't add author comments (`# made by...`). You will still be credited 

### AI generated code
You **may use AI for assistance** in your code, but **you must be the one who's writing it**,
so do not blindly copy paste or let the AI do the work for you.

You have to fully understand be able to explain what your code does.

### One pull request per feature
Your pull requests must have one goal, and not combine irrelevant changes.

Bad examples:
- Fixed node sync and updated 3D avatar models
- Better button order + removed excessive file logging
- Added support for FooBar2D, added script selection indicators

If you want to work on multiple features at once and submit multiple PRs, see the [branches section](#branches).

### Testing
Your code must be tested both manually and via unit tests.

To run unit tests, enable the plugin and inside its menu go to:
**Settings** > **Developer** and press **run unit tests now**.

You will see results in the Godot's output console.
If a test fails (if it didn't fail before your changes), that means you broke something.

If you're not able to fix it, don't hesitate to ask.
