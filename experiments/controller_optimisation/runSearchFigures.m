% Draw the figures of the stored searches. Needs no simulation.
%
% Output: results/figures/optimisation_search_STUDY.png for every study, and the
% membership functions before and after the tuning.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

studies = ["pid", "fuzzy_scaling", "fuzzy_shape"];
titles = ["Search for PID parameters", "Search for fuzzy scaling constants", ...
    "Search for fuzzy membership functions"];
for index = 1:numel(studies)
    study = loadStudy(studies(index));
    figureHandle = plotParameterSearch(study, titles(index));
    saveProjectFigure("optimisation_search_" + studies(index), figureHandle);
    close(figureHandle);
end

figureHandle = plotMembershipComparison(fuzzyConfig(), tunedFuzzyConfig());
saveProjectFigure("optimisation_membership_functions", figureHandle);
close(figureHandle);
