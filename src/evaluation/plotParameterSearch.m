function figureHandle = plotParameterSearch(study, figureTitle)
%PLOTPARAMETERSEARCH Show how a search went and where good candidates lie.
%   FIGUREHANDLE = PLOTPARAMETERSEARCH(STUDY, FIGURETITLE) draws the structure from
%   searchParameters. The first panel shows the score of each simulated candidate
%   in order, and the best score so far. Every other panel shows the score over one
%   parameter. Each point is one candidate, and all parameters change at the same
%   time, so a cloud without a clear lower edge means that the parameter matters
%   little or only together with others.
%
%   Candidates far above the original score are drawn at the upper edge.

arguments
    study (1,1) struct
    figureTitle (1,1) string
end

history = study.history(study.history.Status == "valid", :);
parameters = study.search.parameters;
originalScore = study.history.Score(1);
best = study.best;

% The interesting range is around the best and the original score.
lowest = best.score - 0.1 * originalScore;
highest = min(2 * originalScore, 1.05 * max(history.Score));
shownScore = min(history.Score, highest);
isSampled = history.Phase ~= "refinement";

columnCount = ceil((numel(parameters) + 1) / 2);
figureHandle = figure("Color", "white", "Theme", "light", ...
    "Position", [100 50 420 * columnCount 720]);
layout = tiledlayout(figureHandle, 2, columnCount, "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");
ylabel(layout, "Score (smaller is better)", "FontSize", 10);

axesHandle = nexttile(layout);
applyPlotStyle(axesHandle);
colours = axesHandle.ColorOrder;
number = (1:height(history)).';
drawCandidates(axesHandle, number, shownScore, isSampled, colours);
plot(axesHandle, number, cummin(history.Score), "Color", [0.2 0.2 0.2], "LineWidth", 1.75);
yline(axesHandle, originalScore, "--", "Color", [0.4 0.4 0.4], "LineWidth", 1.25);
xlabel(axesHandle, "Simulated candidate");
legend(axesHandle, ["Sampled", "Refined", "Best so far", "Original"], ...
    "Location", "northeast", "BackgroundAlpha", 0.85, "EdgeColor", "none");
ylim(axesHandle, [lowest highest]);
xlim(axesHandle, [0 height(history) + 1]);

for index = 1:numel(parameters)
    parameter = parameters(index);
    values = history.(parameter.name);
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    drawCandidates(axesHandle, values, shownScore, isSampled, colours);
    plot(axesHandle, values(1), originalScore, "d", "MarkerSize", 9, "LineWidth", 1, ...
        "MarkerFaceColor", [0.45 0.45 0.45], "MarkerEdgeColor", "white");
    plot(axesHandle, best.values(index), best.score, "p", "MarkerSize", 15, "LineWidth", 1, ...
        "MarkerFaceColor", [0.1 0.1 0.1], "MarkerEdgeColor", "white");
    bounds = [parameter.lower parameter.upper];
    if parameter.isLogarithmic
        axesHandle.XScale = "log";
        xlim(axesHandle, bounds .* (bounds(2) / bounds(1)) .^ [-0.03 0.03]);
    else
        xlim(axesHandle, bounds + 0.03 * diff(bounds) * [-1 1]);
    end
    xlabel(axesHandle, parameter.label + " (" + parameter.unit + ")");
    ylim(axesHandle, [lowest highest]);
    if index == 1
        legend(axesHandle, ["Sampled", "Refined", "Original", "Best"], ...
            "Location", "northeast", "BackgroundAlpha", 0.85, "EdgeColor", "none");
    end
end
end

function drawCandidates(axesHandle, horizontal, score, isSampled, colours)
%DRAWCANDIDATES One point per candidate, in another colour and shape per phase.
plot(axesHandle, horizontal(isSampled), score(isSampled), "o", "MarkerSize", 6, ...
    "MarkerFaceColor", colours(1, :), "MarkerEdgeColor", "white");
plot(axesHandle, horizontal(~isSampled), score(~isSampled), "^", "MarkerSize", 6, ...
    "MarkerFaceColor", colours(2, :), "MarkerEdgeColor", "white");
end
