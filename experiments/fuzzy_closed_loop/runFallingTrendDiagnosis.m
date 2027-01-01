function runFallingTrendDiagnosis()
%RUNFALLINGTRENDDIAGNOSIS Why does the rotor undershoot and ripple?
%   Two effects need an explanation: the rotor becomes too slow after a gust,
%   and its speed ripples while the wind rises steadily. Both scenarios run
%   with the rules of the project, and with one rule changed (Zero and Falling:
%   Decrease instead of Hold). The ramp also runs without actuator lag.
%
%   The changes only test the explanation. They are not part of the controller.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
changedConfig = fuzzyConfig();
changedConfig.rules.commands(2, 1) = "Decrease";
projectController = createFuzzyController();
changedController = createFuzzyController(changedConfig);
idealActuator = getPitchActuatorParameters();
idealActuator.timeConstant = 0;

stepRuns = [simulateScenario("wind_step", projectController), ...
    simulateScenario("wind_step", changedController)];
rampRuns = [simulateScenario("wind_ramp", projectController), ...
    simulateScenario("wind_ramp", changedController)];
rampWithoutLag = simulateScenario("wind_ramp", projectController, turbine, idealActuator);

labels = ["Project rules", "One rule changed: Zero, Falling -> Decrease"];
figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 640]);
layout = tiledlayout(figureHandle, 2, 1, "TileSpacing", "compact", "Padding", "compact");
title(layout, "Effect of a missing reaction to a falling speed", ...
    "FontSize", 12, "FontWeight", "bold");
stepAxes = drawRuns(layout, stepRuns, "Sudden wind increase from 14 to 16 m/s", [8 30]);
legend(stepAxes, [labels, "Reference"], "Location", "northeast", "Box", "off");
rampAxes = drawRuns(layout, rampRuns, "Gradual wind increase from 13 to 20 m/s", [5 65]);
xlabel(rampAxes, "Time (s)");
figurePath = saveExperimentOutput("closed_loop_falling_trend_diagnosis", figureHandle, ...
    struct("stepRuns", stepRuns, "rampRuns", rampRuns, "rampWithoutLag", rampWithoutLag));

fprintf("\nSudden wind increase from 14 to 16 m/s\n");
for index = 1:2
    printStepReaction(stepRuns(index), labels(index), turbine);
end

fprintf("\nRipple of the rotor speed while the wind rises from 13 to 20 m/s\n");
fprintf("  %-46s %12s %12s\n", "Peak to peak, slow drift removed", "15 to 25 s", "38 to 48 s");
printRipple(rampRuns(1), labels(1));
printRipple(rampRuns(2), labels(2));
printRipple(rampWithoutLag, "Project rules, actuator without lag");
fprintf("  Figure: %s\n", figurePath);
end

function axesHandle = drawRuns(layout, runs, panelTitle, timeRange)
%DRAWRUNS Plot the rotor speed of both runs with the reference.
axesHandle = nexttile(layout);
applyPlotStyle(axesHandle);
for results = runs
    plot(axesHandle, results.time, results.rotorSpeedRpm, "LineWidth", 1.75);
end
plot(axesHandle, timeRange, runs(1).referenceRotorSpeedRpm(1) * [1 1], "--", ...
    "Color", [0.4 0.4 0.4], "LineWidth", 1.25);
title(axesHandle, panelTitle, "FontSize", 10, "FontWeight", "normal");
ylabel(axesHandle, "Rotor speed (rpm)");
xlim(axesHandle, timeRange);
end

function printStepReaction(results, label, turbine)
%PRINTSTEPREACTION Print the extremes and the pitch angle at the crossing.
[highest, peakIndex] = max(results.rotorSpeedRpm);
[lowest, lowestIndex] = min(results.rotorSpeedRpm);
crossingIndex = peakIndex - 1 + find(results.speedError(peakIndex:end) <= 0, 1);
balanceAngle = rad2deg(findSteadyPitchAngle(turbine, results.windSpeed(crossingIndex)));
fprintf("  %s\n", label);
fprintf("    highest %.3f rpm at %.1f s, lowest %.3f rpm at %.1f s, within 1 %% from %.1f s\n", ...
    highest, results.time(peakIndex), lowest, results.time(lowestIndex), findSettlingTime(results));
fprintf("    back at rated speed at %.1f s with a pitch angle of %.2f deg, balance needs %.2f deg\n", ...
    results.time(crossingIndex), results.pitchAngleDeg(crossingIndex), balanceAngle);
end

function printRipple(results, label)
%PRINTRIPPLE Print the size of the ripple near the start and end of the ramp.
ripple = zeros(1, 2);
timeRanges = [15 25; 38 48]; % s
for row = 1:2
    isInside = results.time >= timeRanges(row, 1) & results.time < timeRanges(row, 2);
    speed = detrend(results.rotorSpeedRpm(isInside));
    ripple(row) = max(speed) - min(speed);
end
fprintf("  %-46s %8.4f rpm %8.4f rpm\n", label, ripple);
end
