function trials = runComparisonCases(names)
%RUNCOMPARISONCASES Simulate, check and store several wind situations.
%   TRIALS = RUNCOMPARISONCASES(NAMES) runs the named cases of comparisonConfig with
%   all four configurations and stores each case with saveComparison. NAMES can also
%   contain the name of an experiment, which stands for all of its cases.
%   TRIALS contains the tables of all cases below each other.
%
%   Cases do not depend on each other, so several MATLAB sessions can share them.
%
%   Example:
%     runComparisonCases(["wind_step", "turbulence_17"]);

arguments
    names (1,:) string {mustBeNonempty}
end

settings = comparisonConfig();
cases = settings.cases;
isKnown = ismember(names, [cases.name, cases.experiment]);
if ~all(isKnown)
    error("fuzzyPitch:runComparisonCases:unknownCase", ...
        "comparisonConfig has no case or experiment called %s.", join(names(~isKnown), ", "));
end
cases = cases(ismember([cases.name], names) | ismember([cases.experiment], names));

trials = table();
for item = cases
    clock = tic;
    comparison = runComparison(item, settings);
    filePath = saveComparison(comparison);
    fprintf("  %d of %d simulations completed in %.0f s, stored in %s\n", ...
        nnz(comparison.trials.Status == "completed"), height(comparison.trials), ...
        toc(clock), filePath);
    trials = [trials; comparison.trials]; %#ok<AGROW>
end
end
