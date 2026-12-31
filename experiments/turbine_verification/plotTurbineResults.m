function figureHandle = plotTurbineResults(results, labels, figureTitle)
%PLOTTURBINERESULTS Plot the main signals of one or more simulations.
%   FIGUREHANDLE = PLOTTURBINERESULTS(RESULTS, LABELS, FIGURETITLE) draws wind
%   speed, aerodynamic power, torque and rotor speed over time.
%
%   Inputs:
%     results     - Structure array from simulateTurbine, at most three runs.
%     labels      - One name per run.
%     figureTitle - Text above the figure.

arguments
    results (1,:) struct
    labels (1,:) string
    figureTitle (1,1) string
end

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 860]);
layout = tiledlayout(figureHandle, 4, 1, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");

drawSignal(layout, results, "windSpeed", 1, "Wind speed (m/s)");
powerAxes = drawSignal(layout, results, "aerodynamicPower", 1e-6, "Aerodynamic power (MW)");
torqueAxes = drawSignal(layout, results, "aerodynamicTorque", 1e-6, "Aerodynamic torque (MN·m)");
speedAxes = drawSignal(layout, results, "rotorSpeedRpm", 1, "Rotor speed (rpm)");
xlabel(speedAxes, "Time (s)");

turbine = getTurbineParameters();
drawReference(powerAxes, turbine.ratedMechanicalPower * 1e-6, "rated");
drawReference(torqueAxes, turbine.generatorTorque * 1e-6, "generator torque");
drawReference(speedAxes, turbine.ratedRotorSpeed * 60 / (2 * pi), "rated");

if numel(results) > 1
    lines = flip(findobj(powerAxes, "Type", "line"));
    legendHandle = legend(powerAxes, lines, labels, "Orientation", "horizontal", "Box", "off");
    legendHandle.Layout.Tile = "south";
end
end

function axesHandle = drawSignal(layout, results, name, scale, label)
%DRAWSIGNAL Plot one signal of every run in its own panel.
axesHandle = nexttile(layout);
applyPlotStyle(axesHandle);
for simulation = results
    plot(axesHandle, simulation.time, simulation.(name) * scale, "LineWidth", 1.75);
end
ylabel(axesHandle, label);

% A constant signal would otherwise fill the panel with rounding errors.
limits = ylim(axesHandle);
if diff(limits) < 0.05 * max(abs(limits))
    ylim(axesHandle, mean(limits) * [0.9 1.1]);
end
end

function drawReference(axesHandle, value, label)
%DRAWREFERENCE Mark a reference value with a dashed line and its name.
limits = ylim(axesHandle);
margin = 0.08 * diff(limits);
ylim(axesHandle, [min(limits(1), value - margin), max(limits(2), value + margin)]);
yline(axesHandle, value, "--", label, "Color", [0.4 0.4 0.4], "FontSize", 8, ...
    "LabelHorizontalAlignment", "right", "LabelVerticalAlignment", "bottom");
end
