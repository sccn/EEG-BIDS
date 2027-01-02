% BIDS_LOADFILE - import JSON or TSV file
%
% Usage:
%    bids_loadfile(localFile, globalFile)
%
% Input:
%   localFile      - Name of the localfile
%   globalFile     - Name of the global file if the local file cannot be
%                    found
%
% Note: keeps name and reference columns as text in channels.tsv and electrodes.tsv.
%       Keeps participant_id as text in participants.tsv.

function data = bids_loadfile(localFile, globalFile, rawFlag)
[~,~,ext] = fileparts(localFile);
data = [];
localFile = dir(localFile);
if nargin > 2
    if ischar(localFile)
        data = importalltxt( localFile );        
    else
        data = importalltxt( fullfile(localFile(1).folder, localFile(1).name) );
    end
    return
end

if ~isempty(localFile)
    if strcmpi(ext, '.tsv')
        data = importtsv( fullfile(localFile(1).folder, localFile(1).name));
    else
        if exist('jsondecode.m','file')
            data = jsondecode( importalltxt( fullfile(localFile(1).folder, localFile(1).name) ));
        else
            data = jsonread(fullfile(localFile(1).folder, localFile(1).name));
        end
    end        
elseif nargin > 1 && ~isempty(globalFile)
    if strcmpi(ext, '.tsv')
        data = importtsv( fullfile(globalFile(1).folder, globalFile(1).name));
    else
        if exist('jsondecode.m','file')
            data = jsondecode( importalltxt( fullfile(globalFile(1).folder, globalFile(1).name) ));
        else
            data = jsonread(fullfile(globalFile(1).folder, globalFile(1).name));
        end
    end
end


% Import full text file
% ---------------------
function str = importalltxt(fileName)

str = [];
fid =fopen(fileName, 'r');
while ~feof(fid)
    str = [str 10 fgetl(fid) ];
end
str(1) = [];
end

% Import tsv file
% ---------------
function res = importtsv( fileName)

% loadtxt splits at every tab: hide tabs inside quoted values.
textFile = fileName;
fid = fopen(fileName, 'r');
if fid < 0
    error('Could not open TSV file %s', fileName);
end
txt = fread(fid, [1 Inf], '*uint8');
fclose(fid);
[first, last] = regexp(char(txt), '(?<=^|[\t\r\n])"(?:[^"\r\n]|"")*"(?=[\t\r\n]|$)', 'start', 'end');
isTab = false(size(txt));
for iVal = 1:length(first)
    isTab(first(iVal):last(iVal)) = txt(first(iVal):last(iVal)) == 9;
end
hasQuotedTab = any(isTab);
if hasQuotedTab
    txt(isTab) = 1;
    textFile = [ tempname '.tsv' ];
    fid = fopen(textFile, 'w');
    if fid < 0
        error('Could not open temporary TSV file %s', textFile);
    end
    cleanupObj = onCleanup(@() delete(textFile));
    bytesWritten = fwrite(fid, txt, 'uint8');
    fclose(fid);
    if bytesWritten ~= numel(txt)
        error('Could not write temporary TSV file %s', textFile);
    end
end

res = loadtxt( textFile, 'verbose', 'off', 'delim', [ 9 ]);

% Restore text columns that can contain numeric-looking labels.
isChannelFile = ~isempty(regexpi(fileName, '(channels|electrodes)\.tsv$', 'once'));
isParticipantFile = ~isempty(regexpi(fileName, '(^|[\\/])participants\.tsv$', 'once'));
if ~isempty(res) && (isChannelFile || isParticipantFile)
    resText = loadtxt( textFile, 'verbose', 'off', 'delim', [ 9 ], 'convert', 'off' );
    textCols = false(1, size(res, 2));
    if isChannelFile
        textCols(1) = true;
        for iCol = 1:size(res, 2)
            if ischar(res{1, iCol}) && any(strcmpi(strtrim(res{1, iCol}), {'name', 'reference'}))
                textCols(iCol) = true;
            end
        end
    else
        % A byte order mark can precede the header, as in pop_importbids.
        textCols = cellfun(@(x) ischar(x) && contains(x, 'participant_id'), res(1,:));
    end
    for iCol = find(textCols)
        for iRow = 1:size(res, 1)
            if isnumeric(res{iRow, iCol}) && ~isempty(res{iRow, iCol})
                res{iRow, iCol} = strtrim(resText{iRow, iCol});
            end
        end
    end
end

if hasQuotedTab
    isText = cellfun(@ischar, res);
    res(isText) = strrep(res(isText), char(1), char(9));
end

for iCol = 1:size(res,2)
    % search for NaNs in numerical array
    indNaNs = cellfun(@(x)strcmpi('n/a', x), res(:,iCol));
    if ~isempty(indNaNs)
        allNonNaNVals = res(find(~indNaNs),iCol);
        allNonNaNVals(1) = []; % header
        testNumeric   = cellfun(@isnumeric, allNonNaNVals);
        if all(testNumeric)
            res(find(indNaNs),iCol) = { NaN };
        elseif ~all(~testNumeric)
            % Convert numerical value back to string
            res(:,iCol) = cellfun(@num2str, res(:,iCol), 'uniformoutput', false);
        end
    end
end
end
end
