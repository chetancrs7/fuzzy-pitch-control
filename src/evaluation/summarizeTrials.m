function summary = summarizeTrials(trials, names, confidenceLevel)
%SUMMARIZETRIALS Statistics of every measure, case and configuration.
%   SUMMARY = SUMMARIZETRIALS(TRIALS, NAMES, CONFIDENCELEVEL) takes the table from
%   runComparison, or several of them below each other, and returns one row for each
%   combination of case, configuration and measure. Columns:
%     Experiment, Case, Configuration, Measure
%     Trials, Completed, Values - Number of simulations, of those that reached their end,
%                         and of those with a value for this measure.
%     Mean, StandardDeviation, Median, Minimum, Maximum, LowerBound, UpperBound -
%                         See calculateTrialStatistics. NaN when the measure has no
%                         meaning in this case or no simulation was completed.
%   Only completed simulations count. When Completed is smaller than Trials, the
%   numbers are too good, because the worst simulations are missing.

arguments
    trials table
    names (1,:) string
    confidenceLevel (1,1) double = 0.95
end

rows = {};
for caseName = unique(trials.Case, "stable").'
    for configuration = unique(trials.Configuration, "stable").'
        group = trials(trials.Case == caseName & trials.Configuration == configuration, :);
        isCompleted = group.Status == "completed";
        for name = names
            values = group.(name)(isCompleted);
            values = values(~isnan(values)); % no meaning, or the rotor did not settle
            statistics = describeMissing();
            if ~isempty(values)
                statistics = calculateTrialStatistics(values, confidenceLevel);
            end
            statistics = rmfield(statistics, "count");
            rows{end + 1, 1} = [table(group.Experiment(1), caseName, configuration, name, ...
                height(group), nnz(isCompleted), numel(values), 'VariableNames', ...
                ["Experiment", "Case", "Configuration", "Measure", "Trials", "Completed", "Values"]), ...
                convertToTableRow(statistics)]; %#ok<AGROW>
        end
    end
end
summary = vertcat(rows{:});
end

function statistics = describeMissing()
%DESCRIBEMISSING The fields of calculateTrialStatistics without any value.
statistics = calculateTrialStatistics(0);
for name = string(fieldnames(statistics)).'
    statistics.(name) = NaN;
end
end
