function figureHandle = plotClosedLoopResults(results, figureTitle, options)
%PLOTCLOSEDLOOPRESULTS Plot the main signals of one closed-loop simulation.
%   FIGUREHANDLE = PLOTCLOSEDLOOPRESULTS(RESULTS, FIGURETITLE) draws the wind,
%   the reaction of the controller and the blades, and the resulting rotor
%   speed and power over time. RESULTS comes from simulateClosedLoop.
%
%   Every figure has the same panels and the same axis limits, so figures of
%   different controllers can be laid side by side. A limit moves only when a
%   signal would otherwise be cut off.
%
%   Optional name-value input:
%     AxisLimits - "common" (default), or "fitted" to enlarge small movements.
%                  Fitted figures must not be compared by eye.

arguments
    results (1,1) struct
    figureTitle (1,1) string
    options.AxisLimits (1,1) string {mustBeMember(options.AxisLimits, ["common", "fitted"])} = "common"
end

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 1000 1000]);
layout = tiledlayout(figureHandle, 4, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");
xlabel(layout, "Time (s)", "FontSize", 10);

% The last two inputs are the common limits and the smallest fitted range.
time = results.time;
drawPanel = @(signals, panelTitle, label, commonLimits, smallestRange) drawSignals( ...
    layout, time, signals, panelTitle, label, commonLimits, smallestRange, options.AxisLimits);
referenceStyle = {"--", "Color", [0.4 0.4 0.4], "LineWidth", 1.25};
showLegend = @(axesHandle, names) legend(axesHandle, names, "Location", "best", "Box", "off");

drawPanel(results.windSpeed, "Wind speed", "Wind speed (m/s)", [12 21], 2);

axesHandle = drawPanel(results.rotorSpeedRpm, ...
    "Rotor speed", "Rotor speed (rpm)", [11.3 12.9], 0.2);
plot(axesHandle, time, results.referenceRotorSpeedRpm, referenceStyle{:});
showLegend(axesHandle, ["Actual", "Reference"]);

axesHandle = drawPanel(results.speedError * 60 / (2 * pi), ...
    "Rotor speed error (actual - reference)", "Speed error (rpm)", [-0.8 0.8], 0.2);
yline(axesHandle, 0, "Color", [0.4 0.4 0.4]);

drawPanel(results.pitchAngleDeg, "Blade pitch angle", "Pitch angle (°)", [4 20], 2);

axesHandle = drawPanel(results.controllerOutputDeg, ...
    "Controller output before its limit", "Pitch rate (°/s)", [-5 5], 0.2);
yline(axesHandle, 0, "Color", [0.4 0.4 0.4]);

axesHandle = drawPanel([results.pitchRateCommandDeg, results.pitchRateDeg], ...
    "Pitch-rate command and movement", "Pitch rate (°/s)", [-5 5], 0.2);
showLegend(axesHandle, ["Command", "Actual blades"]);

drawPanel(results.aerodynamicPower * 1e-6, ...
    "Aerodynamic power (captured from the wind)", "Power (MW)", [0 10], 0.1);

axesHandle = drawPanel(results.electricalPower * 1e-6, ...
    "Electrical power (generated)", "Power (MW)", [4.5 5.5], 0.1);
ratedPower = getTurbineParameters().ratedElectricalPower * 1e-6;
plot(axesHandle, time([1 end]), ratedPower * [1 1], referenceStyle{:});
showLegend(axesHandle, ["Generated", "Rated"]);
end

function axesHandle = drawSignals(layout, time, signals, panelTitle, label, ...
    commonLimits, smallestRange, axisLimits)
%DRAWSIGNALS Plot one or more signals over time in their own panel.
axesHandle = nexttile(layout);
applyPlotStyle(axesHandle);
lines = plot(axesHandle, time, signals, "LineWidth", 1.75);
set(lines(2:end), "LineWidth", 1.25);
title(axesHandle, panelTitle, "FontSize", 10, "FontWeight", "normal");
ylabel(axesHandle, label);
xlim(axesHandle, time([1 end]));

lowest = min(signals, [], "all");
highest = max(signals, [], "all");
margin = 0.05 * (highest - lowest);
limits = commonLimits;
if axisLimits == "fitted"
    % The smallest range keeps the axis from magnifying tiny changes.
    limits = (highest + lowest) / 2 + smallestRange / 2 * [-1 1];
end
if lowest < limits(1) || axisLimits == "fitted"
    limits(1) = min(limits(1), lowest - margin);
end
if highest > limits(2) || axisLimits == "fitted"
    limits(2) = max(limits(2), highest + margin);
end
ylim(axesHandle, limits);
end
