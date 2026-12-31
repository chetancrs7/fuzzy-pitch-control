function figurePath = runInferenceExamples()
%RUNINFERENCEEXAMPLES Show how three inputs become one command each.
%   Each panel shows the combined shape of all active rules on the output
%   axis, and the balance point that becomes the command.

% Make the project functions available when the session is not initialised.
if isempty(which("createPitchFIS"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

config = fuzzyConfig();
fis = createPitchFIS(config);
radPerSecond = 2 * pi / 60;                                 % per rpm

% Speed error (rpm) and its rate of change (rpm per second)
examples = struct( ...
    "name", {"Slightly too fast and speeding up", "Too fast but slowing down", ...
        "Slightly too slow at constant speed"}, ...
    "speedErrorRpm", {0.3, 0.6, -0.36}, ...
    "errorRateRpm", {0.12, -0.24, 0});

figureHandle = figure("Color", "white", "Theme", "light", "Position", [100 100 760 780]);
layout = tiledlayout(figureHandle, numel(examples), 1, "TileSpacing", "compact", "Padding", "compact");
title(layout, "From active rules to one command", "FontSize", 12, "FontWeight", "bold");
xlabel(layout, compose("Pitch-rate command (normalised, 1 = %.0f °/s)", ...
    config.scaling.pitchRateScaleDeg), "FontSize", 9, "Color", [0.4 0.4 0.4]);
ylabel(layout, "Degree of membership", "FontSize", 9, "Color", [0.4 0.4 0.4]);

fprintf("\nInference examples\n");
for index = 1:numel(examples)
    example = examples(index);
    [errorNorm, rateNorm] = normalizeFuzzyInputs(config, ...
        example.speedErrorRpm * radPerSecond, example.errorRateRpm * radPerSecond);
    [output, ~, ~, combinedShape, firing] = evalfis(fis, [errorNorm rateNorm]);
    commandDeg = scalePitchRateOutput(config, output);

    fprintf("  %s: %+.2f rpm, %+.2f rpm/s -> inputs %.4f and %.4f\n", example.name, ...
        example.speedErrorRpm, example.errorRateRpm, errorNorm, rateNorm);
    for rule = find(firing > 0).'
        fprintf("    %.4f  %s\n", firing(rule), describeRule(fis, rule));
    end
    fprintf("    Output %.4f, or %.2f deg/s\n", output, commandDeg);

    drawExample(nexttile(layout), fis, combinedShape, output, commandDeg, example);
    results(index) = struct("example", example, "inputs", [errorNorm rateNorm], ...
        "firing", firing, "combinedShape", combinedShape, "output", output); %#ok<AGROW>
end
figurePath = saveExperimentOutput("fuzzy_inference_examples", figureHandle, struct("results", results));
fprintf("  Figure: %s\n", figurePath);
end

function text = describeRule(fis, index)
%DESCRIBERULE Write a rule with the words of the fuzzy system.
rule = fis.Rules(index);
text = compose("IF %s AND %s THEN %s", ...
    fis.Inputs(1).MembershipFunctions(rule.Antecedent(1)).Name, ...
    fis.Inputs(2).MembershipFunctions(rule.Antecedent(2)).Name, ...
    fis.Outputs(1).MembershipFunctions(rule.Consequent).Name);
end

function drawExample(axesHandle, fis, combinedShape, output, commandDeg, example)
%DRAWEXAMPLE Draw the combined shape and its balance point.
applyPlotStyle(axesHandle);
values = linspace(-1, 1, numel(combinedShape)).';
area(axesHandle, values, combinedShape, "FaceColor", [0.145 0.490 0.878], ...
    "FaceAlpha", 0.35, "EdgeColor", [0.145 0.490 0.878], "LineWidth", 1.5);

functions = fis.Outputs(1).MembershipFunctions;
for index = 1:numel(functions)
    % The outer names start at the edges, so that they stay inside the axes.
    if index == 1
        place = -0.985;
        alignment = "left";
    elseif index == numel(functions)
        place = 0.985;
        alignment = "right";
    else
        place = mean(functions(index).Parameters(2:end-1));
        alignment = "center";
    end
    plot(axesHandle, values, evalmf(functions(index), values), ...
        "Color", [0.72 0.72 0.72], "LineWidth", 0.75);
    text(axesHandle, place, 1.03, ...
        regexprep(functions(index).Name, "([a-z])([A-Z])", "$1 $2"), "FontSize", 8, ...
        "HorizontalAlignment", alignment, "VerticalAlignment", "bottom", ...
        "Color", [0.35 0.35 0.35]);
end
plot(axesHandle, [output output], [0 1], "LineWidth", 2, "Color", [0.957 0.447 0.188]);
text(axesHandle, output + 0.02, 0.9, compose("%.2f, or %+.1f °/s", output, commandDeg), ...
    "FontSize", 9, "FontWeight", "bold", "Color", [0.15 0.15 0.15], ...
    "BackgroundColor", "white", "Margin", 1);
xlim(axesHandle, [-1 1]);
ylim(axesHandle, [0 1.18]);
title(axesHandle, compose("%s: %+.2f rpm, %+.2f rpm per second", example.name, ...
    example.speedErrorRpm, example.errorRateRpm), "FontSize", 10, "FontWeight", "normal");
end
