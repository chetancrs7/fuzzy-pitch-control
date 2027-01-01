function metadata = collectRunMetadata()
%COLLECTRUNMETADATA Facts that trace a stored result to its code.
%   METADATA = COLLECTRUNMETADATA() returns the fields matlabRelease, gitVersion
%   and createdAt. The Git version ends in "-dirty" when the code had changes
%   that were not committed, and is "unknown" without Git.

metadata.matlabRelease = "R" + version("-release");
metadata.gitVersion = "unknown";
metadata.createdAt = datetime("now");

projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
[status, output] = system(sprintf('git -C "%s" describe --always --dirty', projectRoot));
if status == 0
    metadata.gitVersion = strip(string(output));
end
end
