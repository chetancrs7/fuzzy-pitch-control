function comparison = runFilterComparison()
%RUNFILTERCOMPARISON Experiment F: what a filter gains and what it costs.
%   First runs the configured experiment with its filter. Then it repeats two
%   situations with different filter times, including none:
%     - the constant wind and the noise of experiment C. All runs contain exactly
%       the same random errors. This shows what the filter removes.
%     - the sudden wind change of the scenario wind_step with an exact sensor. Here
%       a filter has nothing to remove, so this shows only the cost of its delay.
%   COMPARISON is a table with one row for each filter time and controller. The
%   script recommends no filter time.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

runExperiments("sensor_filter");

configuredTime = disturbanceConfig().sensor.filter.timeConstant;
filterTimes = [0 0.1 0.3 configuredTime 1 1.5]; % s, zero stands for no filter
types = ["fuzzy", "pid"];
comparison = table();
for type = types
    for filterTime = filterTimes
        noisy = simulateWithFilter("sensor_noise", type, filterTime);
        change = simulateWithFilter("wind_step", type, filterTime);

        % The last ten seconds start half a minute after the wind change.
        isLate = change.time >= change.time(end) - 10;
        comparison = [comparison; table(type, filterTime, ...
            noisy.CommandSpread, noisy.BladeTravel, noisy.SpeedSpread, noisy.MeanSpeed, ...
            min(change.rotorSpeedRpm), max(change.rotorSpeedRpm), ...
            max(change.rotorSpeedRpm(isLate)) - min(change.rotorSpeedRpm(isLate)), ...
            'VariableNames', ["Controller", "FilterTime", "CommandSpread", "BladeTravel", ...
            "SpeedSpread", "MeanSpeed", "LowestAfterStep", "HighestAfterStep", ...
            "SwingAfterStep"])]; %#ok<AGROW>
    end
end

fprintf("\nThe same noise (left) and a wind change without noise (right) with different filters\n");
fprintf("%-6s %8s | %9s %12s %22s | %17s %12s\n", "", "Filter", "Command", "Blades", ...
    "Actual rotor speed", "Lowest, highest", "Late swing");
for row = 1:height(comparison)
    entry = comparison(row, :);
    fprintf("%-6s %6.2f s | %5.2f °/s %6.1f °/min %8.3f +/- %.3f rpm | %6.3f %6.3f rpm %8.4f rpm\n", ...
        entry.Controller, entry.FilterTime, entry.CommandSpread, entry.BladeTravel, entry.MeanSpeed, ...
        entry.SpeedSpread, entry.LowestAfterStep, entry.HighestAfterStep, entry.SwingAfterStep);
end

figureHandle = plotComparison(comparison, types, configuredTime);
figurePath = saveExperimentOutput("sensor_filter_comparison", figureHandle, ...
    struct("comparison", comparison));
close(figureHandle);
fprintf("  Figure: %s\n", figurePath);
end

function outcome = simulateWithFilter(name, type, filterTime)
%SIMULATEWITHFILTER One situation with one filter time.
scenario = findScenario(name);
scenario.sensor.filter.isEnabled = filterTime > 0;
if filterTime > 0
    scenario.sensor.filter.timeConstant = filterTime;
end
experiment = createExperiment(scenario, type);
outcome = simulateExperiment(experiment);
if name == "sensor_noise"
    outcome = table2struct(summarizeSimulation(experiment, outcome));
end
end

function figureHandle = plotComparison(comparison, types, configuredTime)
%PLOTCOMPARISON Gain in the upper row, cost in the lower row.
panels = [ ...
    "CommandSpread", "Constant wind with noise: spread of the command", "Pitch rate (°/s)"
    "SpeedSpread", "Constant wind with noise: spread of the actual speed", "Rotor speed (rpm)"
    "LowestAfterStep", "Wind change without noise: lowest speed", "Rotor speed (rpm)"
    "SwingAfterStep", "Wind change without noise: swing that remains after 30 s", "Rotor speed (rpm)"];

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 1000 620]);
layout = tiledlayout(figureHandle, 2, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Effect of the filter time on both controllers", "FontSize", 12, "FontWeight", "bold");
xlabel(layout, "Filter time constant (s), zero is no filter", "FontSize", 10);
for panel = 1:size(panels, 1)
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    for type = types
        rows = comparison.Controller == type;
        plot(axesHandle, comparison.FilterTime(rows), comparison.(panels(panel, 1))(rows), ...
            "-o", "LineWidth", 1.75, "MarkerSize", 5);
    end
    xline(axesHandle, configuredTime, "--", "Color", [0.4 0.4 0.4]);
    title(axesHandle, panels(panel, 2), "FontSize", 10, "FontWeight", "normal");
    ylabel(axesHandle, panels(panel, 3));
    if panel == 1
        legend(axesHandle, ["Fuzzy controller", "PID controller", "Configured filter"], ...
            "Location", "best", "Box", "off");
    end
end
end
