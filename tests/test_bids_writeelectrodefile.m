function test_bids_writeelectrodefile
    disp(which('bids_writeelectrodefile'));
    samplePath = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', samplePath);
    cases = {
        'sub-01_task-rest',                   'sub-01';
        'sub-01_task-rest_run-01',            'sub-01_run-01';
        'sub-01_task-rest_acq-a_run-01',      'sub-01_acq-a_run-01';
        'sub-01_task-rest_run-01_desc-clean', 'sub-01_run-01';
        'sub-01_desc-clean_acq-a_run-01',     'sub-01_acq-a_run-01'
    };
    for k = 1:size(cases, 1)
        folder = tempname;
        mkdir(folder);
        cleanup = onCleanup(@() rmdir(folder, 's'));
        bids_writeelectrodefile(EEG, fullfile(folder, cases{k, 1}), 'export', 'on');
        files = dir(folder);
        names = {files(~[files.isdir]).name};
        base = cases{k, 2};
        expected = {[base '_coordsystem.json'], [base '_electrodes.tsv']};
        assert(isequal(sort(names), expected), 'Unexpected files for %s', cases{k, 1});
    end
    disp('test_bids_writeelectrodefile: 5 cases passed');
end
