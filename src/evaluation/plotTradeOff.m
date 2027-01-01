function figureHandle = plotTradeOff(study, figureTitle)
%PLOTTRADEOFF Speed error against blade movement for every candidate of a search.
%   FIGUREHANDLE = PLOTTRADEOFF(STUDY, FIGURETITLE) draws one point per simulated
%   candidate of searchParameters, averaged over all tuning cases. The best place is
%   the lower left corner: small speed error and little movement.
%
%   The line joins the candidates that no other one beats in both measures at once.
%   Along this line, a smaller speed error always costs more blade movement. Which
%   point on it is best depends only on the weights of the objective.

arguments
    study (1,1) struct
    figureTitle (1,1) string
end

isValid = study.history.Status == "valid";
rows = find(isValid);
measures = cell2mat(cellfun(@(results) averageMeasures(results, ...
    ["PitchTravelRate", "SpeedRmse"]), study.results(isValid), "UniformOutput", false));

% Sorted by movement, a candidate is unbeaten if its error is a new minimum.
[sorted, order] = sortrows(measures);
isUnbeaten = [true; sorted(2:end, 2) < cummin(sorted(1:end - 1, 2))];
unbeaten = sorted(isUnbeaten, :);

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 820 560]);
axesHandle = axes(figureHandle);
applyPlotStyle(axesHandle);
colours = axesHandle.ColorOrder;
others = setdiff(1:numel(rows), order(isUnbeaten));
plot(axesHandle, measures(others, 1), measures(others, 2), "o", "MarkerSize", 6, ...
    "MarkerFaceColor", [0.72 0.72 0.72], "MarkerEdgeColor", "white");
plot(axesHandle, unbeaten(:, 1), unbeaten(:, 2), "-o", "Color", colours(1, :), ...
    "LineWidth", 1.75, "MarkerSize", 7, "MarkerFaceColor", colours(1, :), "MarkerEdgeColor", "white");
plot(axesHandle, measures(1, 1), measures(1, 2), "d", "MarkerSize", 11, "LineWidth", 1, ...
    "MarkerFaceColor", colours(2, :), "MarkerEdgeColor", "white");
best = measures(rows == study.best.index, :);
plot(axesHandle, best(1), best(2), "p", "MarkerSize", 17, "LineWidth", 1, ...
    "MarkerFaceColor", [0.1 0.1 0.1], "MarkerEdgeColor", "white");

% Very poor candidates would squeeze everything else into a corner.
xlim(axesHandle, [0.9 * min(measures(:, 1)), 1.35 * max(measures(1, 1), best(1))]);
ylim(axesHandle, [0.85 * min(measures(:, 2)), 1.8 * measures(1, 2)]);
xlabel(axesHandle, "Blade travel (°/min)");
ylabel(axesHandle, "Speed error, root mean square (% of rated speed)");
title(axesHandle, figureTitle, "FontSize", 12);
legend(axesHandle, ["Other candidates", "Not beaten in both measures", "Original", ...
    "Best score"], "Location", "northeast", "BackgroundAlpha", 0.85, "EdgeColor", "none");
end
