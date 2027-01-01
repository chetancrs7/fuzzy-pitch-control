function [summary, runs] = runExperiments(names, controllerTypes)
%RUNEXPERIMENTS Run a list of experiments with both controllers and report them.
%   SUMMARY = RUNEXPERIMENTS(NAMES) simulates every named scenario of
%   experimentConfig or simulationConfig with the fuzzy and the PID controller.
%   SUMMARY = RUNEXPERIMENTS(NAMES, CONTROLLERTYPES) uses a selection, for example
%   runExperiments("sensor_noise", "pid").
%
%   Both controllers get the same turbine, actuator, wind, measurement errors,
%   start values and time step. runAndStoreExperiment stores the data and the figures of
%   every run. This function also
%     - prints what was stored and whether the run obeys its physical laws
%     - writes results/tables/NAME_summary.csv for each experiment
%     - returns the table from summarizeSimulation with one row per run
%   The second output contains the results as RUNS.NAME.CONTROLLER.

arguments
    names (1,:) string
    controllerTypes (1,:) string = ["fuzzy", "pid"]
end

projectRoot = string(fileparts(fileparts(fileparts(mfilename('fullpath')))));
summary = table();
runs = struct();
for name = names
    rows = table();
    for type = lower(controllerTypes)
        experiment = createExperiment(name, type);
        [results, files] = runAndStoreExperiment(experiment);
        runs.(name).(type) = results;
        rows = [rows; summarizeSimulation(experiment, results)]; %#ok<AGROW>
        printRun(experiment, results, files);
    end
    writetable(rows, fullfile(projectRoot, "results", "tables", name + "_summary.csv"));
    summary = [summary; rows]; %#ok<AGROW>
end
printSummary(summary);
end

function printRun(experiment, results, files)
%PRINTRUN Say what was simulated, whether it is consistent and where it is.
fprintf("\n%s, %s controller\n", experiment.title, experiment.controllerType);
if results.isComplete
    fprintf("  Completed:  %g s\n", results.time(end));
else
    fprintf("  STOPPED at %.1f of %g s: %s\n", ...
        results.time(end), experiment.duration, results.stopReason);
end
checks = checkPhysicalConsistency(results, getTurbineParameters(experiment.turbineConfig), ...
    getPitchActuatorParameters(experiment.actuatorConfig));
fprintf("  Physical consistency: %d of %d checks passed\n", nnz(checks.IsPassed), height(checks));
if ~all(checks.IsPassed)
    disp(checks(~checks.IsPassed, :));
end
fprintf("  Data:   %s\n  Figure: %s\n", files.data, files.figure);
if files.detail ~= ""
    fprintf("  Detail: %s\n", files.detail);
end
end

function printSummary(summary)
%PRINTSUMMARY Show one line per run. The values cover the time after 20 s.
fprintf("\n%-22s %-6s %25s %15s %15s %8s %9s %6s %15s\n", "From 20 s to the end", "", ...
    "Actual rotor speed", "Lowest, highest", "Input error", "Command", "Blades", "Limit", "Power");
for row = 1:height(summary)
    run = summary(row, :);
    fprintf("%-22s %-6s %9.3f +/- %.3f rpm %7.3f %7.3f %+7.3f +/- %.3f " + ...
        "%4.2f °/s %5.1f °/min %4.1f %% %5.3f +/- %.3f MW\n", ...
        run.Experiment, run.Controller, run.MeanSpeed, run.SpeedSpread, run.LowestSpeed, ...
        run.HighestSpeed, run.MeanError, run.ErrorSpread, run.CommandSpread, run.BladeTravel, ...
        run.LimitShare, run.MeanPower, run.PowerSpread);
end
end
