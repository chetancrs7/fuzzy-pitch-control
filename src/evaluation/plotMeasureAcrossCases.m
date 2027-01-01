function figureHandle = plotMeasureAcrossCases(trials, measureName, settings)
%PLOTMEASUREACROSSCASES One measure in every wind situation.
%   FIGUREHANDLE = PLOTMEASUREACROSSCASES(TRIALS, MEASURENAME, SETTINGS) draws the
%   original controllers on the left and the tuned ones on the right, with the same
%   axis. Each bar is one simulation, or the mean of a random case. A thin line then
%   shows one standard deviation in both directions. The value stands next to the bar,
%   because small bars are hard to read beside large ones.
%
%   Inputs:
%     trials      - Tables from runComparison below each other.
%     measureName - Name from settings.measures, for example "SpeedRmse".
%     settings    - Structure from comparisonConfig.
%
%   Cases in which the measure has no meaning are left out. A missing bar always has
%   an explanation: the simulation stopped, or the rotor did not settle.

arguments
    trials table
    measureName (1,1) string
    settings (1,1) struct
end

measure = settings.measures(settings.measures.Name == measureName, :);
summary = summarizeTrials(trials, measureName);
hasValue = groupsummary(summary, "Case", @(values) any(~isnan(values)), "Mean");
cases = settings.cases(ismember([settings.cases.name], hasValue.Case(hasValue.fun1_Mean == 1)));
kinds = ["original", "tuned"];

figureHandle = figure("Color", "white", "Theme", "light", ...
    "Position", [100 50 1150 150 + 30 * max(numel(cases), 6)]);
layout = tiledlayout(figureHandle, 1, 2, "TileSpacing", "compact", "Padding", "compact");
title(layout, measure.Label, "FontSize", 12, "FontWeight", "bold");
xlabel(layout, measure.Label + " (" + measure.Unit + ")", "FontSize", 10);
highest = max([summary.Mean + max(summary.StandardDeviation, 0, "includenan"); summary.Mean]);
highest = max(highest, 1e-3);

for kind = kinds
    configurations = settings.configurations([settings.configurations.settings] == kind);
    axesHandle = nexttile(layout);
    applyPlotStyle(axesHandle);
    for index = 1:numel(configurations)
        drawBars(axesHandle, summary(summary.Configuration == configurations(index).name, :), ...
            trials, cases, configurations(index), (index - 1.5) * 0.38, highest);
    end
    axesHandle.YDir = "reverse";
    axesHandle.YGrid = "off";
    axesHandle.TickLength = [0 0];
    ylim(axesHandle, [0.4 numel(cases) + 0.6]);
    xlim(axesHandle, [0 1.12 * highest]);
    yticks(axesHandle, 1:numel(cases));
    yticklabels(axesHandle, strings(0));
    if kind == kinds(1)
        yticklabels(axesHandle, arrayfun(@describeCase, cases));
    end
    title(axesHandle, upper(extractBefore(kind, 2)) + extractAfter(kind, 1) + " settings", ...
        "FontSize", 10, "FontWeight", "normal");
    bars = findobj(axesHandle, "Type", "bar");
    legend(axesHandle, flip(bars), [configurations.label], "Location", "southoutside", ...
        "Orientation", "horizontal", "Box", "off");
end
end

function drawBars(axesHandle, summary, trials, cases, configuration, offset, highest)
%DRAWBARS One bar per case, with its spread or the reason why it is missing.
[~, order] = ismember([cases.name], summary.Case);
summary = summary(order, :);
positions = (1:numel(cases)).' + offset;
barh(axesHandle, positions, summary.Mean, 0.34, "EdgeColor", "none", ...
    "FaceColor", getConfigurationColour(configuration));
errorbar(axesHandle, summary.Mean, positions, summary.StandardDeviation, "horizontal", ...
    "LineStyle", "none", "Color", [0.3 0.3 0.3], "LineWidth", 1, "CapSize", 4);
barEnd = summary.Mean + max(summary.StandardDeviation, 0);
text(axesHandle, barEnd + 0.01 * highest, positions, compose("%.3g", summary.Mean), ...
    "FontSize", 7, "VerticalAlignment", "middle", "Color", [0.3 0.3 0.3]);
for row = find(isnan(summary.Mean)).'
    isOfCase = trials.Case == summary.Case(row) & trials.Configuration == configuration.name;
    note = "did not settle";
    if all(trials.Status(isOfCase) ~= "completed")
        note = "rotor lost";
    end
    writeNote(axesHandle, positions(row), highest, note, configuration);
end
end

function writeNote(axesHandle, position, highest, note, configuration)
%WRITENOTE Short explanation in place of a bar.
text(axesHandle, 0.01 * highest, position, note, "FontSize", 8, "FontAngle", "italic", ...
    "VerticalAlignment", "middle", "Color", getConfigurationColour(configuration));
end

function label = describeCase(item)
%DESCRIBECASE Experiment and case in one line.
experiment = replace(item.experiment, "_", " ");
experiment = upper(extractBefore(experiment, 2)) + extractAfter(experiment, 1);
label = experiment + ": " + item.label;
if item.experiment == "combined_disturbances"
    label = item.label;
end
end
