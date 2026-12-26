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

    % A missing relative file inherits from its own folder and from above.
    cd(fullfile(ds, 'sub-01'));
    missing = fullfile('eeg', 'sub-01_task-rest_run-2_eeg.json');
    checkImport(missing, '_eeg.json', inherited, '');

    % A recording without its own sidecar inherits from its folder.
    ds = fullfile(folder, 'shared');
    eegFolder = fullfile(ds, 'sub-01', 'eeg');
    mkdir(eegFolder);
    marker = fullfile(ds, 'dataset_description.json');
    writeFile(marker, '{}');
    shared = fullfile(eegFolder, 'sub-01_task-rest_eeg.json');
    writeFile(shared, '{"Manufacturer":"A","EEGReference":"refA"}');
    recording = fullfile(eegFolder, 'sub-01_task-rest_desc-final_eeg.json');
    expected = struct('Manufacturer', 'A', 'EEGReference', 'refA');
    checkImport(recording, '_eeg.json', expected, '');

    % A run-1 sidecar applies to neither an unspecified run nor run-10.
    writeFile(fullfile(eegFolder, 'sub-01_task-rest_run-1_eeg.json'), '{"X":1}');
    checkImport(recording, '_eeg.json', expected, '');
    checkImport(fullfile(eegFolder, 'sub-01_task-rest_run-10_eeg.json'), '_eeg.json', expected, '');

    % The more specific sidecar wins, including when requested directly.
    writeFile(fullfile(eegFolder, 'sub-01_eeg.json'), '{"Manufacturer":"G","InstitutionName":"lab"}');
    expected.InstitutionName = 'lab';
    checkImport(recording, '_eeg.json', expected, '');
    checkImport(shared, '_eeg.json', expected, '');

    % A missing dataset root stops the climb but permits local inheritance.
    delete(marker);
    checkImport(recording, '_eeg.json', expected, noRoot);
    disp('test_bids_importjson: 14 cases passed');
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
