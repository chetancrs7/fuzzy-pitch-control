function filePath = saveResultTable(name, contents)
%SAVERESULTTABLE Write a table to results/tables/NAME.csv and return its path.
%   Units from the property VariableUnits become part of the column titles, for
%   example "SpeedRmse (% of rated)". A file with the same name is replaced. Tables can
%   always be created again from the stored simulations.

arguments
    name (1,1) string
    contents table
end

titles = string(contents.Properties.VariableNames);
units = string(contents.Properties.VariableUnits);
if ~isempty(units)
    hasUnit = units ~= "" & units ~= "-";
    titles(hasUnit) = titles(hasUnit) + " (" + units(hasUnit) + ")";
    contents.Properties.VariableNames = titles;
end
projectRoot = string(fileparts(fileparts(fileparts(mfilename('fullpath')))));
filePath = fullfile(projectRoot, "results", "tables", name + ".csv");
writetable(contents, filePath, "Encoding", "UTF-8");
end
