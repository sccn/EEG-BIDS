% bids_importjson - Import json file following BIDS key-based inheritance rule
%                   (https://bids-specification.readthedocs.io/en/stable/common-principles.html#the-inheritance-principle)
%                   Shared sidecars in the same folder are read first, with
%                   more specific files taking precedence in that folder.
%                   If no parent folder contains README or dataset_description.json,
%                   only files in its folder are read and a warning is printed.
%
% Usage:
%    curjsondata = bids_importjson(curFile, ext)
%
% Inputs:
%  curFile      - [string] full path to the current json file
%  ext          - [string] BIDS post fix extension of the file. 
%                 e.g. _events.json
%
% Outputs:
%   curjsondata     - [struct] json data imported as matlab structure
%
% Author: Dung Truong, 2024
function curjsondata = bids_importjson(curFile, ext, oriFile)
    if nargin < 1
       help bids_importjson
       return
    end
    if nargin < 2
        % no extension is provided. Default to using the filename
        splitted = strsplit(curFile, '_');
        ext = ['_' splitted{end}];
    end
    if nargin < 3
        % no extension is provided. Default to using the filename
        oriFile = curFile;
    end
    % resolve wildcard if applicable
    curFileDir = dir(curFile);
    if ~isempty(curFileDir)
        curFile = fullfile(curFileDir(1).folder, curFileDir(1).name);
    end
    if ~exist(curFile, 'file') || isempty(curFile)
        curjsondata = struct([]);
    else
        curjsondata = readjson(curFile);
    end
    curFolder = fileparts(curFile);
    if isempty(curFolder) && ~isempty(curFile)
        % Continue a relative path from the current folder, as in hasDatasetRoot.
        curFolder = pwd;
        curFile = fullfile(curFolder, curFile);
    end
    % Match whole entities in the requested folder, not in recursive wildcard lookups.
    if nargin < 3 && ~isempty(curFile) && ~contains(oriFile, '*')
        [~, name, extension] = fileparts(char(curFile));
        ownParts = strsplit(name, '_');
        shared = dir(fullfile(curFolder, ['*' ext]));
        names = sort({shared(~[shared.isdir]).name});
        names(strcmp(names, [name extension])) = [];
        count = zeros(1, numel(names));
        for s = 1:numel(names)
            parts = strsplit(names{s}, '_');
            if all(ismember(parts(1:end-1), ownParts(1:end-1)))
                count(s) = numel(parts) - 1;
            end
        end

        % Merge from general to specific, keeping filename order for ties.
        [count, order] = sort(count);
        sharedData = struct([]);
        for s = order(count > 0)
            sharedData = mergeStructures(sharedData, readjson(fullfile(curFolder, names{s})));
        end
        curjsondata = mergeStructures(sharedData, curjsondata);
    end
    % Never climb above the root of the disk.
    climb = ~isTopLevel(curFile) && ~strcmp(fileparts(curFolder), curFolder);
    if climb && nargin < 3 && ~hasDatasetRoot(curFolder)
        warning('bids_importjson:noDatasetRoot', ...
            'No dataset_description.json or README in the folders above %s: reading files in its folder only', curFile);
        climb = false;
    end
    if climb
        upperFile = fullfile(fileparts(fileparts(curFile)), ['*' ext]);
        % resolve wildcard if applicable
        upperFileDir = dir(upperFile);
        if ~isempty(upperFileDir)
            for u=1:numel(upperFileDir)
                % check using rule 2.b and 2.c
                % of https://bids-specification.readthedocs.io/en/stable/common-principles.html#the-inheritance-principle
                upperFileName = upperFileDir(u).name;
                upperFileName_parts = strsplit(upperFileName, '_');
                if contains(oriFile, upperFileName_parts)
                    upperFile = fullfile(upperFileDir(u).folder, upperFileDir(u).name);
                    break
                end
            end
        end
        upperjsondata = bids_importjson(upperFile, ext, oriFile);
        
        % mergeStructures credit: https://www.mathworks.com/matlabcentral/fileexchange/131718-mergestructures-merge-or-concatenate-nested-structures?s_tid=mwa_osa_a
        curjsondata = mergeStructures(curjsondata, upperjsondata);
    end

    function res = readjson(file)
        if exist('jsondecode.m','file')
            res = jsondecode( importalltxt( file ));
        else
            res = jsonread(file);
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

    % Check this folder and its parents before looking for inherited sidecars.
    function res = hasDatasetRoot(folder)
        res = true;
        while true
            if isempty(folder), folder = pwd; end % Continue a relative path from the current folder.
            if isTopLevel(fullfile(folder, 'x.json')), return; end
            parent = fileparts(folder);
            if strcmp(parent, folder), break; end
            folder = parent;
        end
        res = false;
    end

    function res = isTopLevel(curfile)
        res = true;
        if ~isempty(curfile)
            curpath = fileparts(curfile);
            files = dir(curpath);
            if ~isempty(files)
                for f=1:numel(files)
                    if ~files(f).isdir && (strcmp(files(f).name, 'README') || strcmp(files(f).name, 'dataset_description.json'))
                        res = true;
                        return
                    end
                end
            end
            res = false;
        end
    end
end
    