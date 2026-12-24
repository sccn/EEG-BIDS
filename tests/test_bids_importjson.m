function test_bids_importjson
    disp(which('bids_importjson'));
    folder = tempname;
    ds = fullfile(folder, 'ds');
    mkdir(fullfile(ds, 'sub-01', 'eeg'));
    original = pwd;
    cleanup = onCleanup(@() removeTree(original, folder));

    parent = folder;
    while true
        assert(~isfile(fullfile(parent, 'README')) && ~isfile(fullfile(parent, 'dataset_description.json')), ...
            'Cannot test a missing dataset root. Found a root file in %s.', parent);
        if strcmp(fileparts(parent), parent), break; end
        parent = fileparts(parent);
    end

    eeg = fullfile('sub-01', 'eeg', 'sub-01_task-rest_eeg.json');
    events = fullfile('sub-01', 'eeg', 'sub-01_task-rest_events.json');
    file = fullfile(ds, eeg);
    writeFile(file, '{"TaskName":"rest","SamplingFrequency":256}');
    writeFile(fullfile(ds, 'task-rest_eeg.json'), '{"PowerLineFrequency":50}');
    own = jsondecode(fileread(file));
    noRoot = 'bids_importjson:noDatasetRoot';

    % Without a dataset root, ignore even a matching parent sidecar.
    checkImport(file, '_eeg.json', own, noRoot);
    checkImport(fullfile(ds, events), '_events.json', struct([]), noRoot);
    checkImport('', '_events.json', struct([]), '');
    cd(ds);
    checkImport(eeg, '_eeg.json', own, noRoot);

    % Either root file allows inheritance.
    inherited = own;
    inherited.PowerLineFrequency = 50;
    writeFile('dataset_description.json', '{}');
    checkImport(file, '_eeg.json', inherited, '');
    delete('dataset_description.json');
    writeFile('README', 'Test dataset');
    checkImport(file, '_eeg.json', inherited, '');
    checkImport(events, '_events.json', struct([]), '');

    % A missing relative file can inherit from above the current folder.
    cd(fullfile(ds, 'sub-01'));
    missing = fullfile('eeg', 'sub-01_task-rest_run-2_eeg.json');
    checkImport(missing, '_eeg.json', struct('PowerLineFrequency', 50), '');
    disp('test_bids_importjson: 8 cases passed');
end

function checkImport(file, ext, expected, warningId)
    lastwarn('');
    actual = bids_importjson(file, ext);
    [msg, id] = lastwarn;
    assert(isequaln(actual, expected), 'Unexpected metadata for %s', file);
    if isempty(warningId)
        assert(isempty(msg), 'Unexpected warning for %s: %s', file, msg);
    else
        assert(strcmp(id, warningId), 'Expected warning %s for %s, got %s', warningId, file, id);
    end
end

function writeFile(file, contents)
    fid = fopen(file, 'w');
    fprintf(fid, '%s', contents);
    fclose(fid);
end

function removeTree(original, folder)
    cd(original);
    rmdir(folder, 's');
end
