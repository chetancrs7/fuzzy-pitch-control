function figureHandle = plotActuatorResults(results, columnTitles, figureTitle)
%PLOTACTUATORRESULTS Plot requested and actual pitch movement.
%   FIGUREHANDLE = PLOTACTUATORRESULTS(RESULTS, COLUMNTITLES, FIGURETITLE)
%   draws one column per simulation, with pitch rate above pitch angle.
%
%   Inputs:
%     results      - Structure array from simulatePitchActuator.
%     columnTitles - One title per simulation.
%     figureTitle  - Text above the figure.

arguments
    results (1,:) struct
    columnTitles (1,:) string
    figureTitle (1,1) string
end

actuator = getPitchActuatorParameters();
columnCount = numel(results);
figureHandle = figure("Color", "white", "Theme", "light", ...
    "Position", [100 100 760 560]);
layout = tiledlayout(figureHandle, 2, columnCount, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");

rateLimits = rad2deg(actuator.maxPitchRate) * [-1 1];
angleLimits = rad2deg([actuator.minPitchAngle, actuator.maxPitchAngle]);

for column = 1:columnCount
    simulation = results(column);

    rateAxes = nexttile(layout, column);
    applyPlotStyle(rateAxes);
    lineColours = rateAxes.ColorOrder;
    requestLine = stairs(rateAxes, simulation.time, simulation.requestedPitchRateDeg, ...
        "--", "LineWidth", 1.5, "Color", lineColours(2, :));
    actualLine = plot(rateAxes, simulation.time, simulation.pitchRateDeg, ...
        "LineWidth", 1.75, "Color", lineColours(1, :));
    widenLimits(rateAxes, [rateLimits, simulation.requestedPitchRateDeg.']);
    drawLimits(rateAxes, rateLimits, ["lower rate limit", "upper rate limit"]);
    ylabel(rateAxes, "Pitch rate (°/s)");
    title(rateAxes, columnTitles(column), "FontSize", 10, "FontWeight", "normal");

    angleAxes = nexttile(layout, columnCount + column);
    applyPlotStyle(angleAxes);
    plot(angleAxes, simulation.time, simulation.pitchAngleDeg, ...
        "LineWidth", 1.75, "Color", lineColours(1, :));
    % An angle limit is drawn only when the blades reached it. Otherwise it
    % would squeeze the movement into a small part of the panel.
    wasReached = ismembertol(angleLimits, simulation.pitchAngleDeg(simulation.isAngleLimited), 1e-9);
    widenLimits(angleAxes, [angleLimits(wasReached), simulation.pitchAngleDeg.']);
    names = ["lower angle limit", "upper angle limit"];
    drawLimits(angleAxes, angleLimits(wasReached), names(wasReached));
    ylabel(angleAxes, "Pitch angle (°)");
    xlabel(angleAxes, "Time (s)");
end

legendHandle = legend(rateAxes, [requestLine, actualLine], ["requested", "actual"], ...
    "Orientation", "horizontal", "Box", "off");
legendHandle.Layout.Tile = "south";
end

function widenLimits(axesHandle, values)
%WIDENLIMITS Leave space around the shown values.
margin = max(0.12 * (max(values) - min(values)), 0.5);
ylim(axesHandle, [min(values) - margin, max(values) + margin]);
end

function drawLimits(axesHandle, values, names)
%DRAWLIMITS Mark limits with a dotted line and their name.
for index = 1:numel(values)
    if startsWith(names(index), "upper")
        position = "top";
    else
        position = "bottom";
    end
    yline(axesHandle, values(index), ":", names(index), "Color", [0.4 0.4 0.4], ...
        "FontSize", 8, "LabelHorizontalAlignment", "right", ...
        "LabelVerticalAlignment", position);
end
end
