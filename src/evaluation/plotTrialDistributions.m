function figureHandle = plotTrialDistributions(trials, cases, measureNames, settings, figureTitle)
%PLOTTRIALDISTRIBUTIONS Every simulation of random cases, and not only the means.
%   FIGUREHANDLE = PLOTTRIALDISTRIBUTIONS(TRIALS, CASES, MEASURENAMES, SETTINGS,
%   FIGURETITLE) draws one row of panels per case and one column per measure. Each pale
%   dot is one seed. The large dot is the mean, and its line the confidence interval of
%   the mean. All panels of one measure share their axis, which starts at zero when
%   the measure cannot be negative.
%
%   Inputs:
%     trials   - Tables from runComparison below each other.
%     cases    - Elements of comparisonConfig().cases with seeds.
%     settings - Structure from comparisonConfig.

arguments
    trials table
    cases (1,:) struct {mustBeNonempty}
    measureNames (1,:) string {mustBeNonempty}
    settings (1,1) struct
    figureTitle (1,1) string
end

configurations = settings.configurations;
trials = trials(ismember(trials.Case, [cases.name]) & trials.Status == "completed", :);
figureHandle = figure("Color", "white", "Theme", "light", ...
    "Position", [100 50 330 * numel(measureNames) + 60, 150 + 240 * numel(cases)]);
layout = tiledlayout(figureHandle, numel(cases), numel(measureNames), ...
    "TileSpacing", "compact", "Padding", "compact");
title(layout, figureTitle, "FontSize", 12, "FontWeight", "bold");

for row = 1:numel(cases)
    for name = measureNames
        measure = settings.measures(settings.measures.Name == name, :);
        axesHandle = nexttile(layout);
        applyPlotStyle(axesHandle);
        for index = 1:numel(configurations)
            isShown = trials.Case == cases(row).name & ...
                trials.Configuration == configurations(index).name;
            drawTrials(axesHandle, index, trials.(name)(isShown), ...
                getConfigurationColour(configurations(index)), settings.statistics.confidenceLevel);
        end
        xlim(axesHandle, [0.5 numel(configurations) + 0.5]);
        ylim(axesHandle, findLimits(trials.(name)));
        xticks(axesHandle, 1:numel(configurations));
        xticklabels(axesHandle, replace([configurations.label], ", ", "\newline"));
        axesHandle.XGrid = "off";
        if row == 1
            title(axesHandle, measure.Label, "FontSize", 10, "FontWeight", "normal");
        end
        label = measure.Unit;
        if name == measureNames(1)
            label = [cases(row).label, measure.Unit];
        end
        ylabel(axesHandle, label);
    end
end
end

function drawTrials(axesHandle, position, values, colour, confidenceLevel)
%DRAWTRIALS Single values side by side, and their mean with its interval.
if isempty(values)
    return
end
shift = linspace(-0.22, 0.10, max(numel(values), 2)).';
scatter(axesHandle, position + shift(1:numel(values)), values, 20, colour, "filled", ...
    "MarkerFaceAlpha", 0.35);
statistics = calculateTrialStatistics(values, confidenceLevel);
errorbar(axesHandle, position + 0.27, statistics.mean, ...
    statistics.mean - statistics.lowerBound, statistics.upperBound - statistics.mean, ...
    "o", "Color", colour, "MarkerFaceColor", colour, "MarkerSize", 6, "LineWidth", 1.5, ...
    "CapSize", 6);
end

function limits = findLimits(values)
%FINDLIMITS Axis that contains all values and zero.
limits = [min([0; 1.08 * values]), max([0; 1.08 * values])];
if limits(1) == limits(2)
    limits = [0 1];
end
end
