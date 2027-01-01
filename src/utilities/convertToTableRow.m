function row = convertToTableRow(values, prefix)
%CONVERTTOTABLEROW Turn a structure of numbers into a table with one row.
%   ROW = CONVERTTOTABLEROW(VALUES) names each column like the field, with a capital
%   letter at the start: speedRmse becomes SpeedRmse.
%   ROW = CONVERTTOTABLEROW(VALUES, PREFIX) puts a word before every name.

arguments
    values (1,1) struct
    prefix (1,1) string = ""
end

row = struct2table(values);
names = string(row.Properties.VariableNames);
row.Properties.VariableNames = prefix + upper(extractBefore(names, 2)) + extractAfter(names, 1);
end
