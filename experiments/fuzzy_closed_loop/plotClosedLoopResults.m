function figureHandle = plotClosedLoopResults(results, figureTitle)
%PLOTCLOSEDLOOPRESULTS Plot the main signals of one closed-loop simulation.
%   FIGUREHANDLE = PLOTCLOSEDLOOPRESULTS(RESULTS, FIGURETITLE) draws the wind,
%   the reaction of the controller and the blades, and the resulting rotor
%   speed and power over time. RESULTS comes from simulateClosedLoop.

arguments
    results (1,1) struct
    figureTitle (1,1) string
end

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 1000 820]);
layout = tiledlayout(figureHandle, 3, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");

drawPanel(layout, results.time, results.windSpeed, ...
    "Wind speed", "Wind speed (m/s)", 2);

axesHandle = drawPanel(layout, results.time, results.rotorSpeedRpm, ...
    "Rotor speed", "Rotor speed (rpm)", 0.2);
plot(axesHandle, results.time, results.referenceRotorSpeedRpm, "--", ...
    "Color", [0.4 0.4 0.4], "LineWidth", 1.25);
legend(axesHandle, ["Actual", "Reference"], "Location", "best", "Box", "off");

drawPanel(layout, results.time, results.pitchAngleDeg, ...
    "Blade pitch angle", "Pitch angle (°)", 2);

axesHandle = drawPanel(layout, results.time, results.speedError * 60 / (2 * pi), ...
    "Rotor speed error (actual - reference)", "Speed error (rpm)", 0.2);
yline(axesHandle, 0, "Color", [0.4 0.4 0.4]);

axesHandle = drawPanel(layout, results.time, results.pitchRateCommandDeg, ...
    "Pitch rate", "Pitch rate (°/s)", 0.2);
plot(axesHandle, results.time, results.pitchRateDeg, "LineWidth", 1.5);
legend(axesHandle, ["Command", "Actual blades"], "Location", "best", "Box", "off");
xlabel(axesHandle, "Time (s)");

axesHandle = drawPanel(layout, results.time, results.electricalPower * 1e-6, ...
    "Electrical power", "Power (MW)", 0.1);
ratedPower = getTurbineParameters().ratedElectricalPower * 1e-6;
plot(axesHandle, results.time([1 end]), ratedPower * [1 1], "--", ...
    "Color", [0.4 0.4 0.4], "LineWidth", 1.25);
legend(axesHandle, ["Generated", "Rated"], "Location", "best", "Box", "off");
xlabel(axesHandle, "Time (s)");
end

function axesHandle = drawPanel(layout, time, values, panelTitle, label, smallestRange)
%DRAWPANEL Plot one signal over time in its own panel.
%   SMALLESTRANGE keeps the axis from magnifying tiny changes.
axesHandle = nexttile(layout);
applyPlotStyle(axesHandle);
plot(axesHandle, time, values, "LineWidth", 1.75);
title(axesHandle, panelTitle, "FontSize", 10, "FontWeight", "normal");
ylabel(axesHandle, label);
xlim(axesHandle, time([1 end]));

centre = (max(values) + min(values)) / 2;
halfRange = max(0.55 * (max(values) - min(values)), smallestRange / 2);
ylim(axesHandle, centre + halfRange * [-1 1]);
end
