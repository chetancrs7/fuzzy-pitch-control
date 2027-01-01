function figureHandle = plotControllerResponses(runs, configurations, figureTitle, options)
%PLOTCONTROLLERRESPONSES Signals of several controllers in the same wind.
%   FIGUREHANDLE = PLOTCONTROLLERRESPONSES(RUNS, CONFIGURATIONS, FIGURETITLE) draws
%   wind speed, actual rotor speed with its reference, speed error, pitch angle,
%   pitch-rate command and electrical power.
%
%   Inputs:
%     runs           - Field of the same name from runComparison: one field with the
%                      complete signals for each configuration.
%     configurations - The elements of comparisonConfig().configurations to draw.
%
%   Optional name-value input:
%     TimeRange - Start and end of the section to draw (s). Default: everything.
%
%   A simulation that stopped early ends with a cross.

arguments
    runs (1,1) struct
    configurations (1,:) struct {mustBeNonempty}
    figureTitle (1,1) string
    options.TimeRange (1,2) double {mustBeReal} = [0 Inf]
end

panels = { ...
    "windSpeed", 1, "Wind speed", "Wind speed (m/s)", 2
    "rotorSpeedRpm", 1, "Actual rotor speed and reference", "Rotor speed (rpm)", 0.3
    "speedError", NaN, "Speed error, with the band of ±1 %", "Error (% of rated)", 2.4
    "pitchAngleDeg", 1, "Blade pitch angle", "Pitch angle (°)", 2
    "pitchRateCommandDeg", 1, "Pitch-rate command to the actuator", "Command (°/s)", 2
    "electricalPower", 1e-6, "Electrical power and rated power", "Power (MW)", 0.3};

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 1100 900]);
layout = tiledlayout(figureHandle, 3, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");
xlabel(layout, "Time (s)", "FontSize", 10);
grey = [0.35 0.35 0.35];

for panel = 1:height(panels)
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    lowest = Inf;
    highest = -Inf;
    lines = gobjects(1, 0);
    for configuration = configurations
        [time, values, reference] = pickSignal(runs.(configuration.name), panels{panel, 1}, ...
            panels{panel, 2}, options.TimeRange);
        lines(end + 1) = plot(axesHandle, time, values, "LineWidth", 1.5, ...
            "Color", getConfigurationColour(configuration)); %#ok<AGROW>
        if ~runs.(configuration.name).isComplete && panel > 1
            plot(axesHandle, time(end), values(end), "x", "MarkerSize", 11, "LineWidth", 2, ...
                "Color", getConfigurationColour(configuration));
        end
        lowest = min([lowest; values]);
        highest = max([highest; values]);
    end
    % A signal that jumps a lot would hide the calmer one, so the calm one comes last.
    [~, order] = sort(arrayfun(@(line) std(line.YData), lines), "descend");
    for line = lines(order)
        uistack(line, "top");
    end
    if panel == 1
        set(lines, "Color", grey); % all controllers have the same wind
    elseif panel == 2 || panel == 6
        yline(axesHandle, reference, "--", "Color", grey, "LineWidth", 1);
    elseif panel == 3
        yline(axesHandle, [-1 1], ":", "Color", grey, "LineWidth", 1);
    end
    middle = (lowest + highest) / 2;
    range = max(1.1 * (highest - lowest), panels{panel, 5});
    ylim(axesHandle, middle + range / 2 * [-1 1]);
    xlim(axesHandle, findShownRange(runs, configurations, options.TimeRange));
    title(axesHandle, panels{panel, 3}, "FontSize", 10, "FontWeight", "normal");
    ylabel(axesHandle, panels{panel, 4});
end
legendHandle = legend(axesHandle, lines, [configurations.label], ...
    "Orientation", "horizontal", "Box", "off", "FontSize", 10);
legendHandle.Layout.Tile = "north";
end

function [time, values, reference] = pickSignal(run, name, factor, timeRange)
%PICKSIGNAL One signal in the unit of its panel, and its rated value.
isShown = run.time >= timeRange(1) & run.time <= timeRange(2);
if nnz(isShown) < 2
    error("fuzzyPitch:plotControllerResponses:emptyRange", ...
        "The simulation has no data between %g and %g s.", timeRange(1), timeRange(2));
end
time = run.time(isShown);
values = run.(name)(isShown) * factor;
reference = NaN;
switch name
    case "speedError"
        values = 100 * run.speedError(isShown) ./ run.referenceRotorSpeed(isShown);
    case "rotorSpeedRpm"
        reference = run.referenceRotorSpeedRpm(1);
    case "electricalPower"
        reference = getTurbineParameters().ratedElectricalPower * factor;
end
end

function range = findShownRange(runs, configurations, timeRange)
%FINDSHOWNRANGE Time axis that covers the longest simulation.
lastTime = max(arrayfun(@(configuration) runs.(configuration.name).time(end), configurations));
range = [max(0, timeRange(1)), min(lastTime, timeRange(2))];
end
