function tables = createPerformanceTables(trials, settings)
%CREATEPERFORMANCETABLES All result tables of the controller comparison.
%   TABLES = CREATEPERFORMANCETABLES(TRIALS, SETTINGS) takes the tables from
%   runComparison below each other and the structure from comparisonConfig. Fields:
%     overall     - The most important measures. One row per case and configuration.
%     speed, transient, power, pitch - All measures of one kind, in the same form.
%     statistics  - Mean, standard deviation, median, minimum, maximum and confidence
%                   interval of every measure in the random cases.
%     differences - The paired comparisons of settings.pairs, see comparePairedTrials.
%     tuning      - Original against tuned settings of each controller.
%   In the first five tables, a random case shows the mean over its seeds.
%   VariableUnits contains the units. NaN means that a measure is not available: it has
%   no meaning in this case, the rotor did not settle, or the simulation stopped.

arguments
    trials table
    settings (1,1) struct
end

measures = settings.measures;
summary = summarizeTrials(trials, measures.Name.', settings.statistics.confidenceLevel);

tables.overall = arrangeMeans(summary, measures, ["SpeedRmse", "SpeedMae", "MaxSpeedError", ...
    "Overshoot", "SettlingTime", "RecoveryTime", "PowerRmse", "PitchTravelRate", ...
    "PitchReversalRate", "LimitRequestShare"]);
for group = ["speed", "transient", "power"]
    tables.(group) = arrangeMeans(summary, measures, measures.Name(measures.Group == group).');
end
tables.pitch = arrangeMeans(summary, measures, ...
    measures.Name(ismember(measures.Group, ["pitch", "request"])).');

isRandom = ismember(summary.Case, unique(trials.Case(~isnan(trials.Seed))));
tables.statistics = summary(isRandom & summary.Values > 0, :);
[~, order] = ismember(tables.statistics.Measure, measures.Name);
tables.statistics = addvars(tables.statistics, measures.Unit(order), ...
    'After', "Measure", 'NewVariableNames', "Unit");

tables.differences = table();
for pair = settings.pairs
    tables.differences = [tables.differences; ...
        comparePairedTrials(trials, pair, settings.statistics)];
end
tables.tuning = compareTuning(summary, measures, settings);
end

function means = arrangeMeans(summary, measures, names)
%ARRANGEMEANS One row per case and configuration, and one column per measure.
isFirst = summary.Measure == summary.Measure(1);
means = summary(isFirst, ["Experiment", "Case", "Configuration", "Trials", "Completed"]);
units = strings(1, width(means));
for name = names
    means.(name) = summary.Mean(summary.Measure == name);
    units(end + 1) = measures.Unit(measures.Name == name); %#ok<AGROW>
end
means.Properties.VariableUnits = units;
end

function tuning = compareTuning(summary, measures, settings)
%COMPARETUNING Values before and after the tuning, and the change in percent.
tuning = table();
for controller = unique([settings.configurations.controllerType], "stable")
    isOfType = [settings.configurations.controllerType] == controller;
    kinds = [settings.configurations.settings];
    names = [settings.configurations.name];
    original = summary(summary.Configuration == names(isOfType & kinds == "original"), :);
    tuned = summary(summary.Configuration == names(isOfType & kinds == "tuned"), :);
    isShown = ismember(original.Measure, ["SpeedRmse", "MaxSpeedError", "Overshoot", ...
        "SettlingTime", "RecoveryTime", "PowerFluctuation", "PitchTravelRate", "LimitRequestShare"]);
    original = original(isShown, :);
    tuned = tuned(isShown, :);
    [~, order] = ismember(original.Measure, measures.Name);
    change = tuned.Mean - original.Mean;
    changePercent = 100 * change ./ original.Mean;
    changePercent(~isfinite(changePercent)) = NaN; % no percentage of zero
    tuning = [tuning; table(repmat(controller, height(original), 1), original.Case, ...
        original.Measure, measures.Unit(order), original.Mean, tuned.Mean, change, ...
        changePercent, tuned.Trials - tuned.Completed, 'VariableNames', ["Controller", ...
        "Case", "Measure", "Unit", "Original", "Tuned", "Change", "ChangePercent", ...
        "TunedNotCompleted"])]; %#ok<AGROW>
end
end
