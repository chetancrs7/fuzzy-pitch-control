# Development guidelines

These conventions apply to all code in the project. `startup.m` and `src/utilities/checkEnvironment.m` are working examples of them.

## 1. Naming

| Item | Convention | Example |
|---|---|---|
| Function and its file | lowerCamelCase, starting with a verb | `calculateRotorTorque.m` |
| Configuration function | lowerCamelCase, ending in `Config` | `turbineConfig.m` |
| Class and its file | UpperCamelCase | `ProjectFoundationTest.m` |
| Test class | Subject followed by `Test` | `PitchActuatorTest.m` |
| Variable and structure field | lowerCamelCase, descriptive | `rotorSpeed` |
| Logical value | Starts with `is`, `has` or `was` | `isAvailable` |
| Table variable | UpperCamelCase | `IsRequired` |
| Folder | lowercase with underscores | `steady_state` |
| Simulink model | lowercase with underscores | `complete_system.slx` |

All functions on the MATLAB path share one namespace. Before naming a new function, check that the name is free:

```matlab
which proposedName -all
```

Never name a file after a MATLAB function. A file called `run.m`, for example, could hide MATLAB's own `run`.

### Units

Calculations use SI units: metres, seconds, kilograms, radians, watts and newton-metres. Any variable in another unit carries the unit in its name, for example `pitchAngleDeg` or `rotorSpeedRpm`. Convert at the boundaries, such as when reading configuration or drawing a plot, and not in the middle of a calculation.

Mixing degrees with radians, or rpm with rad/s, causes no MATLAB error. It only produces wrong results.

## 2. Functions

- Put one main function in each file. Helpers used only there go below it as local functions.
- Pass everything a function needs as an input, and return everything it produces.
- Do not use global variables. Hidden inputs make results hard to reproduce.
- Separate calculation from printing, plotting and file access, so that calculations can be tested alone.
- Use a script only for short interactive work, not for project logic.

## 3. Input and output validation

Validate inputs of functions that other modules call, using an `arguments` block:

```matlab
arguments
    windSpeed (1,1) double {mustBeFinite, mustBePositive}
end
```

Avoid heavy validation in functions that run at every simulation step. Validate the configuration once before the simulation starts instead. Check that simulation results are finite before saving or evaluating them.

## 4. Errors and warnings

- Use `error` when the result would be wrong or meaningless, and `warning` when work can safely continue.
- Always include an identifier in the form `fuzzyPitch:functionName:problem`.
- Say what went wrong, where, and what the user can do about it.
- Do not catch an error only to hide it.

```matlab
error("fuzzyPitch:startup:missingConfig", ...
    "Cannot find projectConfig.m in %s. Restore the config folder from Git.", folder);
```

## 5. Documentation comments

Every function starts with help text that MATLAB can show through `help functionName`. It contains a one-line summary, the inputs and outputs with their **units**, and any assumption with its ID from [assumptions.md](assumptions.md).

Comments in the code explain *why* something is done. Equations and parameters name their source.

## 6. Configuration

- Physical and controller parameters live in functions in `config`, which return a structure.
- Every physical value has a unit and a source in a comment next to it.
- Algorithms receive the configuration as an input. They do not contain unexplained numbers.
- An experiment changes a copy of the configuration, never the shared defaults.
- Tuned parameters have their own functions, such as `tunedPidConfig`. They never overwrite the original values, and they name the search that produced them.

## 7. Testing

| Folder | Purpose |
|---|---|
| `tests/unit` | One function or module at a time |
| `tests/integration` | Several modules together, such as the closed loop |
| `tests/validation` | Comparison of the model with published reference values |

Run all tests after `startup`:

```matlab
results = runtests("tests", "IncludeSubfolders", true)
assertSuccess(results)
```

- Check the number of tests in the output. MATLAB skips a test file that it cannot load and shows only a warning, so an empty result is not a pass.
- Add tests in the same branch as the code that they cover.
- Compare decimal numbers with a tolerance, and explain the chosen tolerance.
- Tests must restore the path and current folder, and must not write to the real `results` folder.
- Passing tests show that the tested cases work. They do not prove that a controller is stable.

## 8. Random numbers

Turbulence and noise need random numbers, but experiments must be repeatable. Create a separate random stream for every source, from a seed stored in the configuration:

```matlab
seed = disturbanceConfig().sensor.noise.seed;
noise = randn(createRandomStream("noise", seed), 100, 1);
```

`createRandomStream` keeps the sources independent, even when they use the same seed. Add a new source at the end of its list, because another order would change every stored result.

Do not use `rng("shuffle")` in experiments. For a controller comparison, give both controllers the same seeds. `checkIdenticalConditions` confirms that the wind and the noise were the same. Save the seed with the results.

## 9. Figures and results

| Output | Location |
|---|---|
| Figures | `results/figures` |
| Metric tables | `results/tables` |
| Closed-loop simulations | `results/simulations/<scenario>`, written by `saveSimulationResult` |
| Data of other figures | `results/simulations`, written by `saveExperimentOutput` |
| Parameter searches | `results/optimisation/<study>`, written by `saveStudy` |
| Controller comparisons | `results/comparison/<experiment>`, written by `saveComparison` |

- Name files `<experiment>_<content>_<controller>`, for example `wind_step_rotor_speed_fuzzy.png`. Use `comparison` instead of a controller name when both are shown.
- Closed-loop simulations are named `<scenario>_<controller>_<date>_<time>.mat` and never replaced. The same applies to parameter searches and comparisons. Figures and their data are replaced, because they can be drawn again.
- Use the common axes of `plotClosedLoopResults` for figures that will be compared by eye.
- Every axis has a label with a unit. Every figure with more than one line has a legend.
- Export with `exportgraphics`. Use PNG for documents and PDF for print.
- Save the configuration, random seed, MATLAB release and Git commit with each set of results.
- Git ignores generated results because the code can recreate them. Add a deliberate reference result with `git add -f`.
- Never edit results by hand.

## 10. Git

- `main` always holds working code. Never commit to it directly.
- Work on one branch per milestone or change, named by type:

| Prefix | Use |
|---|---|
| `feat/` | New functionality |
| `experiment/` | Experiments and studies, such as a parameter search |
| `fix/` | Bug fixes |
| `docs/` | Documentation only |
| `chore/` | Structure, setup and maintenance |

- Split the work into small commits with one logical change each.
- Write commit messages as `type: emoji short lowercase description`, for example:

```
feat: ✨ model the rotor speed dynamics
fix: 🐛 correct the generator torque units
test: ✅ check steady pitch angles against the report
docs: 📝 describe the turbine model
chore: 🔧 update the project stage
```

- Before merging, all tests pass, the documents match the code and the pull request has been reviewed.
- Do not force-push shared branches, and do not discard someone else's uncommitted work.
- Git cannot merge two versions of a Simulink model line by line. Only one branch at a time should change a given `.slx` file.

## 11. Checklist for finishing a milestone

1. All tests pass in the project's MATLAB release.
2. `codeIssues` reports nothing that has not been considered.
3. `currentStage` in `config/projectConfig.m` is up to date.
4. The requirements, assumptions and README describe what now exists.
5. No result or claim appears without the code that produced it.
