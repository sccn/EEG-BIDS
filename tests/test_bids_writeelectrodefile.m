function test_bids_writeelectrodefile
    disp(which('bids_writeelectrodefile'));
    samplePath = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', samplePath);
    % Input stem, electrode stem, coordinate stem, parent folder
    cases = {
        'sub-01_task-rest',                   'sub-01',              'sub-01',       '';
        'sub-01_task-rest_run-01',            'sub-01_run-01',       'sub-01',       '';
        'sub-01_task-rest_acq-a_run-01',      'sub-01_acq-a_run-01', 'sub-01_acq-a', '';
        'sub-01_task-rest_run-01_desc-clean', 'sub-01_run-01',       'sub-01',       '';
        'sub-01_desc-clean_acq-a_run-01',     'sub-01_acq-a_run-01', 'sub-01_acq-a', '';
        'sub-01_task-rest_run-01_desc-clean', 'sub-01_run-01',       'sub-01',       'task-rest';
        'sub-01_task-rest_run-01_desc-clean', 'sub-01_run-01',       'sub-01',       'desc-clean';
        'sub-01_task-rest_run-01_desc-clean', 'sub-01_run-01',       'sub-01',       fullfile('my_task-a_b', 'x_desc-c');
        'sub-01_run-01',                     'sub-01_run-01',       'sub-01',       'task-rest'
    };
    for k = 1:size(cases, 1)
        root = tempname;
        folder = fullfile(root, 'direct', cases{k, 4});
        mkdir(folder);
        cleanup = onCleanup(@() rmdir(root, 's'));
        bids_writeelectrodefile(EEG, fullfile(folder, cases{k, 1}), 'export', 'on');
        files = dir(fullfile(root, '**', '*'));
        files = files(~[files.isdir]);
        base = cases{k, 2};
        expected = {[cases{k, 3} '_coordsystem.json'], [base '_electrodes.tsv']};
        assert(isequal(sort({files.name}), expected) && all(strcmp({files.folder}, folder)), ...
            'Unexpected files for %s in %s', cases{k, 1}, folder);
    end

    for name = {'task-rest', 'desc-clean'}
        root = tempname;
        mkdir(root);
        cleanup = onCleanup(@() rmdir(root, 's'));
        pop_saveset(EEG, 'filename', 'r1.set', 'filepath', root);
        s = struct('file', {{fullfile(root, 'r1.set')}}, 'session', 1, 'run', 1, 'task', {{'rest'}});
        target = fullfile(root, 'study', name{1});
        bids_export(s, 'targetdir', target, 'taskName', 'rest', 'elecexport', 'on');

        recording = dir(fullfile(root, '**', '*_eeg.set'));
        electrodes = dir(fullfile(root, '**', '*_electrodes.tsv'));
        coords = dir(fullfile(root, '**', '*_coordsystem.json'));
        assert(isscalar(recording) && isscalar(electrodes) && isscalar(coords) && ...
            startsWith(recording.folder, [target filesep]) && ...
            strcmp(recording.folder, electrodes.folder) && strcmp(recording.folder, coords.folder), ...
            'Expected one recording and both electrode files side by side in %s', target);
    end
    disp('test_bids_writeelectrodefile: 11 cases passed');
end
