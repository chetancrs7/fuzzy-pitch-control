function figureHandle = plotComparisonOverview(differences, pair, settings)
%PLOTCOMPARISONOVERVIEW Which configuration is better in which situation?
%   FIGUREHANDLE = PLOTCOMPARISONOVERVIEW(DIFFERENCES, PAIR, SETTINGS) draws one field
%   for each case and tested measure. A coloured field means that the difference is
%   large enough to matter and, in a random case, not explained by chance. The colour
%   names the better configuration. Each field contains both values, and a question
%   mark when a difference that matters is possible but not shown.
%
%   Inputs:
%     differences - Table from comparePairedTrials.
%     pair        - One element of comparisonConfig().pairs.
%     settings    - Structure from comparisonConfig.

arguments
    differences table
    pair (1,1) struct
    settings (1,1) struct
end

differences = differences(differences.Pair == pair.name, :);
measures = [settings.statistics.testedMeasures.name];
cases = settings.cases(ismember([settings.cases.name], differences.Case));
configurations = settings.configurations;
first = configurations([configurations.name] == pair.first);
second = configurations([configurations.name] == pair.second);

height = 165 + 31 * numel(cases); % pixels, with 110 for the titles and 45 for the legend
figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 50 1250 height]);
axesHandle = axes(figureHandle, "NextPlot", "add", "YDir", "reverse", "TickLength", [0 0], ...
    "FontSize", 9, "XAxisLocation", "top", "Box", "off", ...
    "Position", [0.25, 50 / height, 0.73, (height - 165) / height]);
for row = 1:numel(cases)
    for column = 1:numel(measures)
        entry = differences(differences.Case == cases(row).name & ...
            differences.Measure == measures(column), :);
        drawField(axesHandle, row, column, entry, first, second);
    end
end
xlim(axesHandle, [0.5 numel(measures) + 0.5]);
ylim(axesHandle, [0.5 numel(cases) + 0.5]);
xticks(axesHandle, 1:numel(measures));
[~, order] = ismember(measures, settings.measures.Name);
xticklabels(axesHandle, replace(settings.measures.Label(order), ...
    [", ", " per minute", "Power fluctuation"], ...
    [",\newline", "\newlineper minute", "Power\newlinefluctuation"]) + ...
    "\newline(" + settings.measures.Unit(order) + ")");
axesHandle.XTickLabelRotation = 0;
yticks(axesHandle, 1:numel(cases));
yticklabels(axesHandle, replace([cases.experiment], "_", " ") + ": " + [cases.label]);
figureTitle = title(axesHandle, pair.title + ": which one is better where?   (values: " + ...
    first.label + " | " + second.label + ")", "FontSize", 11);
figureTitle.HorizontalAlignment = "left";
figureTitle.Units = "pixels";
figureTitle.Position(1:2) = [0, axesHandle.Position(4) * height + 62];

samples = [patch(axesHandle, NaN, NaN, paleColour(first)), ...
    patch(axesHandle, NaN, NaN, paleColour(second)), patch(axesHandle, NaN, NaN, neutralColour())];
legend(axesHandle, samples, [first.label + " is better", second.label + " is better", ...
    "No difference that matters, or not shown"], "Orientation", "horizontal", "Box", "off", ...
    "Location", "southoutside");
end

function drawField(axesHandle, row, column, entry, first, second)
%DRAWFIELD Coloured rectangle with the values of both configurations.
colour = neutralColour();
if entry.Better == first.name
    colour = paleColour(first);
elseif entry.Better == second.name
    colour = paleColour(second);
end
rectangle(axesHandle, "Position", [column - 0.5, row - 0.5, 1, 1], "FaceColor", colour, ...
    "EdgeColor", "white", "LineWidth", 1.5);
label = compose("%.3g | %.3g", entry.MeanFirst, entry.MeanSecond);
if entry.Finding == "stopped"
    words = ["rotor lost", "completed"];
    label = words(1 + (entry.Better == first.name)) + " | " + ...
        words(1 + (entry.Better == second.name));
elseif entry.Finding == "not shown"
    label = label + "  ?";
end
text(axesHandle, column, row, label, "HorizontalAlignment", "center", "FontSize", 9, ...
    "Color", [0.15 0.15 0.15]);
end

function colour = paleColour(configuration)
%PALECOLOUR Light version of the colour, so that dark text stays readable.
colour = 0.45 * getConfigurationColour(configuration) + 0.55;
end

function colour = neutralColour()
%NEUTRALCOLOUR Grey for fields without a better configuration.
colour = [0.93 0.93 0.93];
end
