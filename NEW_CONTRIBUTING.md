# Contributing
Guidelines on how you should contribute to GodotTogether.

## Bug reports and suggestions

To report a bug or suggest something, [open an issue](https://github.com/wolfyxon/godotTogether/issues/).

Make sure to explain everything in great detail.

## Contributing code
You can contribute to the project by directly writing code and then submitting it via pull requests.

### Rules
- [Use separate branches](#branches)
- [Follow the code style](#style)
- [No vibecoding](#ai-generated-code)
- [Test your changes manually and via unit tests](#testing)
- One pull request per feature/change
- Don't add any author comments or labels (`# made by...`)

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
todo

### AI generated code
You **may use AI for assistance** in your code, but **you must be the one who's writing it**.

You have to be able to explain what your code does.

### Testing
Your code must be tested both manually and via unit tests.

To run unit tests, enable the plugin and inside its menu go to:
**Settings** > **Developer** and press **run unit tests now**.

You will see results in the Godot's output console.
If a test fails (if it didn't fail before your changes), that means you broke something.

If you're not able to fix it, don't hesitate to ask.
