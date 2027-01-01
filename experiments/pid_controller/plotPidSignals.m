function figureHandle = plotPidSignals(results, figureTitle)
%PLOTPIDSIGNALS Plot what happened inside the PID controller.
%   FIGUREHANDLE = PLOTPIDSIGNALS(RESULTS, FIGURETITLE) draws the three
%   contributions, the derivative before and after its filter, and the command
%   before and after the output limit. RESULTS comes from simulateClosedLoop
%   with the controller from createPidController.

arguments
    results (1,1) struct
    figureTitle (1,1) string
end

signals = results.controller;
time = results.time;

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 1000 620]);
layout = tiledlayout(figureHandle, 2, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");

axesHandle = drawPanel(layout, "Contributions to the command", "Pitch rate (°/s)");
plot(axesHandle, time, [signals.proportionalDeg, signals.integralDeg, signals.derivativeDeg], ...
    "LineWidth", 1.75);
legend(axesHandle, ["Proportional", "Integral", "Derivative"], "Location", "best", "Box", "off");

axesHandle = drawPanel(layout, "Integral contribution alone", "Pitch rate (°/s)");
plot(axesHandle, time, signals.integralDeg, "LineWidth", 1.75, ...
    "Color", axesHandle.ColorOrder(2, :));

axesHandle = drawPanel(layout, "Rate of change of the speed error", "Error rate (rad/s²)");
plot(axesHandle, time, signals.speedErrorRate, "LineWidth", 3, "Color", [0.75 0.75 0.75]);
plot(axesHandle, time, signals.filteredErrorRate, "LineWidth", 1.5, ...
    "Color", axesHandle.ColorOrder(3, :));
legend(axesHandle, ["Raw", "Filtered"], "Location", "best", "Box", "off");
xlabel(axesHandle, "Time (s)");

axesHandle = drawPanel(layout, "Output limit of the controller", "Pitch rate (°/s)");
plot(axesHandle, time, signals.unlimitedCommandDeg, "LineWidth", 3, "Color", [0.75 0.75 0.75]);
plot(axesHandle, time, signals.pitchRateCommandDeg, "LineWidth", 1.5, ...
    "Color", axesHandle.ColorOrder(1, :));
limit = pidConfig().outputLimitDeg;
yline(axesHandle, [-limit, limit], "--", "Color", [0.4 0.4 0.4], "LineWidth", 1.25);
% The extra space below the lower limit line holds the legend.
highest = 1.15 * max([limit; abs(signals.unlimitedCommandDeg)]);
ylim(axesHandle, [-2 * highest, highest]);
legend(axesHandle, ["Before the limit", "After the limit", "Limit"], "Location", "southeast", "Box", "off");
xlabel(axesHandle, "Time (s)");

xlim(findobj(layout, "Type", "axes"), time([1 end]));
end

function axesHandle = drawPanel(layout, panelTitle, label)
%DRAWPANEL Create one empty panel.
axesHandle = nexttile(layout);
applyPlotStyle(axesHandle);
yline(axesHandle, 0, "Color", [0.75 0.75 0.75], "HandleVisibility", "off");
title(axesHandle, panelTitle, "FontSize", 10, "FontWeight", "normal");
ylabel(axesHandle, label);
end
