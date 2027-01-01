function performance = readPowerCoefficientTable(filePath)
%READPOWERCOEFFICIENTTABLE Read a rotor performance file in ROSCO format.
%   PERFORMANCE = READPOWERCOEFFICIENTTABLE(FILEPATH) returns a structure:
%     tipSpeedRatio    - Column vector of tip-speed ratios (-).
%     pitchAngleDeg    - Row vector of blade pitch angles (deg).
%     powerCoefficient - Matrix (-) with one row per tip-speed ratio and one
%                        column per pitch angle.
%
%   FILEPATH can be a complete path or one that starts at the project folder.
%
%   The file also contains thrust and torque coefficients. The model needs
%   neither, because torque follows from the power coefficient.

arguments
    filePath (1,1) string
end

projectFile = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), filePath);
if isfile(projectFile)
    filePath = projectFile;
elseif ~isfile(filePath)
    error("fuzzyPitch:readPowerCoefficientTable:fileNotFound", ...
        "Cannot find the rotor performance file %s.", filePath);
end
lines = strip(readlines(filePath));

pitchAngleDeg = readNumbersAfter(lines, "# Pitch angle vector", filePath);
tipSpeedRatio = readNumbersAfter(lines, "# TSR vector", filePath);

headerIndex = findHeader(lines, "# Power coefficient", filePath);
dataLines = lines(headerIndex + 1:end);
dataLines = dataLines(dataLines ~= "");
lastDataLine = find(startsWith(dataLines, "#"), 1) - 1;
if ~isempty(lastDataLine)
    dataLines = dataLines(1:lastDataLine);
end

values = sscanf(join(dataLines), "%f");
expectedCount = numel(tipSpeedRatio) * numel(pitchAngleDeg);
if numel(dataLines) ~= numel(tipSpeedRatio) || numel(values) ~= expectedCount
    error("fuzzyPitch:readPowerCoefficientTable:sizeMismatch", ...
        "Expected %d power coefficients in %d rows, but found %d in %d rows in %s.", ...
        expectedCount, numel(tipSpeedRatio), numel(values), numel(dataLines), filePath);
end

performance.tipSpeedRatio = tipSpeedRatio(:);
performance.pitchAngleDeg = pitchAngleDeg(:).';
performance.powerCoefficient = ...
    reshape(values, numel(pitchAngleDeg), numel(tipSpeedRatio)).';
end

function values = readNumbersAfter(lines, header, filePath)
%READNUMBERSAFTER Read the numbers on the line that follows a header.
values = sscanf(lines(findHeader(lines, header, filePath) + 1), "%f");
end

function index = findHeader(lines, header, filePath)
%FINDHEADER Return the index of the first line that starts with HEADER.
index = find(startsWith(lines, header), 1);
if isempty(index)
    error("fuzzyPitch:readPowerCoefficientTable:missingSection", ...
        "Cannot find the section ""%s"" in %s.", header, filePath);
end
end
