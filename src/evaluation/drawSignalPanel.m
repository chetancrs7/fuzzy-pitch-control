function axesHandle = drawSignalPanel(layout, time, signals, panelTitle, label, ...
    commonLimits, smallestRange, axisLimits)
%DRAWSIGNALPANEL Plot one or more signals over time in their own panel.
%   AXESHANDLE = DRAWSIGNALPANEL(LAYOUT, TIME, SIGNALS, PANELTITLE, LABEL,
%   COMMONLIMITS) adds a panel to a tiled layout. SIGNALS has one column per
%   line. COMMONLIMITS are the limits of the vertical axis in every figure. A
%   limit moves only when a signal would otherwise be cut off.
%
%   DRAWSIGNALPANEL(..., SMALLESTRANGE, "fitted") fits the axis to the signals
%   instead. It covers at least SMALLESTRANGE, so that tiny changes are not
%   magnified.

arguments
    layout (1,1) matlab.graphics.layout.TiledChartLayout
    time (:,1) double
    signals (:,:) double
    panelTitle (1,1) string
    label (1,1) string
    commonLimits (1,2) double
    smallestRange (1,1) double = 0
    axisLimits (1,1) string {mustBeMember(axisLimits, ["common", "fitted"])} = "common"
end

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
