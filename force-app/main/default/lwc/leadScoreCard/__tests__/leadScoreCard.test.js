import { createElement } from 'lwc';
import LeadScoreCard from 'c/leadScoreCard';
import getCard from '@salesforce/apex/LeadScoreController.getCard';
import rescore from '@salesforce/apex/LeadScoreController.rescore';
import explain from '@salesforce/apex/LeadScoreController.explain';
import draft from '@salesforce/apex/LeadScoreController.draft';

jest.mock('@salesforce/apex/LeadScoreController.getCard', () => ({ default: jest.fn() }), { virtual: true });
jest.mock('@salesforce/apex/LeadScoreController.rescore', () => ({ default: jest.fn() }), { virtual: true });
jest.mock('@salesforce/apex/LeadScoreController.explain', () => ({ default: jest.fn() }), { virtual: true });
jest.mock('@salesforce/apex/LeadScoreController.draft', () => ({ default: jest.fn() }), { virtual: true });

// Fictional sample data.
const CARD = {
    aiMode: 'Prompt Template',
    aiExplanation: null,
    aiSource: null,
    result: {
        score: 82,
        grade: 'A',
        nextBestAction: 'Call now.',
        reasons: [
            { factor: 'Timeline', points: 25, reason: 'Ready to move now' },
            { factor: 'Response Speed', points: -8, reason: 'First response took over an hour' }
        ]
    }
};

const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function mount() {
    const el = createElement('c-lead-score-card', { is: LeadScoreCard });
    el.recordId = '00Q000000000001AAA';
    document.body.appendChild(el);
    return el;
}

describe('c-lead-score-card', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it('renders score, grade, reason chips and next best action', async () => {
        getCard.mockResolvedValue(CARD);
        const el = mount();
        await flush();
        expect(el.shadowRoot.querySelector('.ring_score').textContent).toBe('82');
        expect(el.shadowRoot.querySelector('.grade_a').textContent).toBe('Grade A');
        const chips = [...el.shadowRoot.querySelectorAll('.chip')].map((c) => c.textContent);
        expect(chips).toEqual(['+25 Ready to move now', '-8 First response took over an hour']);
        expect(el.shadowRoot.querySelector('.chip_down')).not.toBeNull();
        expect(el.shadowRoot.querySelector('.nba').textContent).toBe('Call now.');
    });

    it('shows a saved explanation and the AI source', async () => {
        getCard.mockResolvedValue({ ...CARD, aiExplanation: 'Saved text.', aiSource: 'Models API' });
        const el = mount();
        await flush();
        expect(el.shadowRoot.querySelector('.ai_text').textContent).toBe('Saved text.');
        expect(el.shadowRoot.textContent).toContain('Written by: Models API');
    });

    it('explains, drafts, and rescores on click', async () => {
        getCard.mockResolvedValue(CARD);
        explain.mockResolvedValue({ text: 'Because.', source: 'Models API' });
        draft.mockResolvedValue({ text: 'Hi there.', subject: 'Hello', source: 'Rules fallback', fallbackReason: 'AI Mode is Off' });
        rescore.mockResolvedValue({ ...CARD, result: { ...CARD.result, score: 40, grade: 'C', reasons: [] } });
        const el = mount();
        await flush();
        const buttons = el.shadowRoot.querySelectorAll('lightning-button');
        buttons[0].click();
        await flush();
        expect(el.shadowRoot.querySelector('.ai_text').textContent).toBe('Because.');
        buttons[1].click();
        await flush();
        expect(draft).toHaveBeenCalledWith({ leadId: '00Q000000000001AAA', channel: 'Email' });
        expect(el.shadowRoot.querySelector('.ai_subject').textContent).toBe('Subject: Hello');
        expect(el.shadowRoot.textContent).toContain('AI unavailable, used rules');
        buttons[2].click();
        await flush();
        expect(draft).toHaveBeenCalledWith({ leadId: '00Q000000000001AAA', channel: 'SMS' });
        el.shadowRoot.querySelector('lightning-button-icon').click();
        await flush();
        expect(el.shadowRoot.querySelector('.ring_score').textContent).toBe('40');
        expect(el.shadowRoot.textContent).toContain('No scoring signals yet.');
    });

    it('shows errors', async () => {
        getCard.mockRejectedValue({ body: { message: 'No access' } });
        const el = mount();
        await flush();
        expect(el.shadowRoot.querySelector('.slds-text-color_error').textContent).toBe('No access');
    });
});
