function figureHandle = plotConfigurationComparison(comparison, figureTitle)
%PLOTCONFIGURATIONCOMPARISON Compare settings of one controller, case by case.
%   FIGUREHANDLE = PLOTCONFIGURATIONCOMPARISON(COMPARISON, FIGURETITLE) draws the
%   table from compareConfigurations. The first panel shows the score of each case,
%   and the others show four measures in their own units: speed error, overshoot,
%   blade travel and requests at the fastest pitch rate. Shorter bars are better.

arguments
    comparison table
    figureTitle (1,1) string
end

configurations = unique(comparison.Configuration, "stable");
cases = unique(comparison.Case, "stable");
panels = { ...
    "Score", "Score", "Score (-)"
    "SpeedRmse", "Speed error (root mean square)", "% of rated speed"
    "Overshoot", "Largest overshoot", "% of rated speed"
    "PitchTravelRate", "Blade travel", "°/min"
    "LimitRequestShare", "Requests at the fastest pitch rate", "% of the time"};

figureHandle = figure("Color", "white", "Theme", "light", ...
    "Position", [100 50 1500 200 + 32 * numel(cases)]);
layout = tiledlayout(figureHandle, 1, height(panels), "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");

for panel = 1:height(panels)
    values = zeros(numel(cases), numel(configurations));
    for column = 1:numel(configurations)
        rows = comparison(comparison.Configuration == configurations(column), :);
        [~, order] = ismember(cases, rows.Case);
        values(:, column) = rows.(panels{panel, 1})(order);
    end
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    bars = barh(axesHandle, 1:numel(cases), values, 0.75, "EdgeColor", "white", "LineWidth", 1);
    colours = [0.65 0.65 0.65; axesHandle.ColorOrder];
    for column = 1:numel(bars)
        bars(column).FaceColor = colours(column, :);
    end
    axesHandle.YDir = "reverse";
    axesHandle.YGrid = "off";
    ylim(axesHandle, [0.4 numel(cases) + 0.6]);
    if all(values < 1e-3, "all")
        xlim(axesHandle, [0 1]); % otherwise the axis would start at -1
    end
    yticks(axesHandle, 1:numel(cases));
    yticklabels(axesHandle, strings(0));
    if panel == 1
        yticklabels(axesHandle, replace(cases, "_", " "));
        labels = replace(configurations, "_", " ");
        labels = upper(extractBefore(labels, 2)) + extractAfter(labels, 1);
        legendHandle = legend(axesHandle, labels, "Orientation", "horizontal", "Box", "off");
        legendHandle.Layout.Tile = "south";
    end
    title(axesHandle, panels{panel, 2}, "FontSize", 10, "FontWeight", "normal");
    xlabel(axesHandle, panels{panel, 3});
end
end
