function figureHandle = plotConfigurationResponses(runs, figureTitle, timeRange)
%PLOTCONFIGURATIONRESPONSES Signals of several settings in the same case.
%   FIGUREHANDLE = PLOTCONFIGURATIONRESPONSES(RUNS, FIGURETITLE) draws wind speed,
%   actual rotor speed, pitch angle and the distance that the blades have turned since
%   the start, in both directions. The distance shows the activity better than the
%   command, which is only a solid area when the sensor is noisy. RUNS is a
%   structure with one field per configuration, each from simulateExperiment. All
%   runs must belong to the same case, so they share the wind.
%   FIGUREHANDLE = PLOTCONFIGURATIONRESPONSES(RUNS, FIGURETITLE, TIMERANGE) shows
%   only the time between the two values (s).

arguments
    runs (1,1) struct
    figureTitle (1,1) string
    timeRange (1,2) double = [0 Inf]
end

names = string(fieldnames(runs)).';
time = runs.(names(1)).time;
isShown = time >= timeRange(1) & time <= timeRange(2);
collect = @(signal) cell2mat(arrayfun(@(name) runs.(name).(signal)(isShown), names, ...
    "UniformOutput", false));
time = time(isShown);

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 1000 760]);
layout = tiledlayout(figureHandle, 2, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");
xlabel(layout, "Time (s)", "FontSize", 10);
colours = [0.55 0.55 0.55; 0.145 0.490 0.878; 0.957 0.447 0.188; 0 0.722 0.580];

wind = collect("windSpeed");
drawSignalPanel(layout, time, wind(:, 1), "Wind speed", "Wind speed (m/s)", [0 1], 2, "fitted");
axesHandle = drawSignalPanel(layout, time, collect("rotorSpeedRpm"), ...
    "Actual rotor speed", "Rotor speed (rpm)", [0 1], 0.4, "fitted");
paintLines(axesHandle, colours);
plot(axesHandle, time, runs.(names(1)).referenceRotorSpeedRpm(isShown), "--", ...
    "Color", [0.2 0.2 0.2], "LineWidth", 1);
axesHandle = drawSignalPanel(layout, time, collect("pitchAngleDeg"), ...
    "Blade pitch angle", "Pitch angle (°)", [0 1], 2, "fitted");
paintLines(axesHandle, colours);
pitchAngles = collect("pitchAngleDeg");
distance = cumsum([zeros(1, numel(names)); abs(diff(pitchAngles))]);
axesHandle = drawSignalPanel(layout, time, distance, ...
    "Distance turned by the blades", "Distance (°)", [0 1], 1, "fitted");
lines = paintLines(axesHandle, colours);

labels = replace(names, "_", " ");
labels = upper(extractBefore(labels, 2)) + extractAfter(labels, 1);
legendHandle = legend(axesHandle, lines, labels, "Orientation", "horizontal", "Box", "off");
legendHandle.Layout.Tile = "north";
end

function lines = paintLines(axesHandle, colours)
%PAINTLINES Give each configuration the same colour in every panel.
lines = flip(findobj(axesHandle, "Type", "line")); % in the order of drawing
for index = 1:numel(lines)
    lines(index).Color = colours(index, :);
    lines(index).LineWidth = 1.5;
end
end
