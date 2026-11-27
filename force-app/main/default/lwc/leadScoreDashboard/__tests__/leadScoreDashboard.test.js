import { createElement } from 'lwc';
import LeadScoreDashboard from 'c/leadScoreDashboard';
import getDashboard from '@salesforce/apex/LeadScoreDashboardController.getDashboard';

jest.mock(
    '@salesforce/apex/LeadScoreDashboardController.getDashboard',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

// Fictional sample payload.
const SAMPLE = {
    scored: 4,
    averageScore: 55.5,
    grades: [
        { label: 'A', count: 1 },
        { label: 'B', count: 1 },
        { label: 'C', count: 1 },
        { label: 'D', count: 1 }
    ],
    histogram: [
        { label: '0 to 9', count: 1 },
        { label: '50 to 59', count: 2 },
        { label: '90 to 100', count: 1 }
    ],
    byChannel: [
        { label: 'Referral', count: 2, average: 80 },
        { label: 'Web Form', count: 2, average: 31 }
    ],
    hotLeads: [
        {
            id: '00Q000000000001AAA',
            name: 'Sample Lead',
            score: 92,
            grade: 'A',
            channel: 'Referral',
            topReasons: '+25 Ready to move now',
            nextBestAction: 'Call now.'
        }
    ]
};

const flush = () => Promise.resolve();

describe('c-lead-score-dashboard', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('renders kpis, grade mix, histogram, channels and hot leads', async () => {
        const el = createElement('c-lead-score-dashboard', { is: LeadScoreDashboard });
        document.body.appendChild(el);
        getDashboard.emit(SAMPLE);
        await flush();
        const kpis = [...el.shadowRoot.querySelectorAll('.kpi_value')].map((k) => k.textContent);
        expect(kpis).toEqual(['4', '55.5', '25%']);
        expect(el.shadowRoot.querySelectorAll('.stack_seg').length).toBe(4);
        expect(el.shadowRoot.querySelectorAll('.hist_col').length).toBe(3);
        const rows = [...el.shadowRoot.querySelectorAll('.row_label')].map((r) => r.textContent);
        expect(rows).toEqual(['Referral', 'Web Form']);
        expect(el.shadowRoot.querySelector('tbody tr').textContent).toContain('Sample Lead');
    });

    it('shows an empty state with no scored leads', async () => {
        const el = createElement('c-lead-score-dashboard', { is: LeadScoreDashboard });
        document.body.appendChild(el);
        getDashboard.emit({ ...SAMPLE, scored: 0, averageScore: null, hotLeads: [] });
        await flush();
        expect(el.shadowRoot.textContent).toContain('No scored leads yet.');
        expect(el.shadowRoot.querySelector('.kpi_value').textContent).toBe('0');
    });

    it('shows an error message', async () => {
        const el = createElement('c-lead-score-dashboard', { is: LeadScoreDashboard });
        document.body.appendChild(el);
        getDashboard.error({ message: 'Boom' });
        await flush();
        expect(el.shadowRoot.querySelector('.slds-text-color_error')).not.toBeNull();
    });
});
