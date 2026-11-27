import { LightningElement, api } from 'lwc';
import getCard from '@salesforce/apex/LeadScoreController.getCard';
import rescore from '@salesforce/apex/LeadScoreController.rescore';
import explain from '@salesforce/apex/LeadScoreController.explain';
import draft from '@salesforce/apex/LeadScoreController.draft';

const GRADE_CLASS = { A: 'grade grade_a', B: 'grade grade_b', C: 'grade grade_c', D: 'grade grade_d' };

export default class LeadScoreCard extends LightningElement {
    @api recordId;
    card;
    error;
    busy = false;
    aiText;
    aiSubject;
    aiSource;
    aiLabel;
    aiNote;

    connectedCallback() {
        this.load();
    }

    async load() {
        try {
            this.card = await getCard({ leadId: this.recordId });
            this.error = undefined;
            if (this.card.aiExplanation && !this.aiText) {
                this.showAi('Latest explanation', { text: this.card.aiExplanation, source: this.card.aiSource });
            }
        } catch (e) {
            this.error = (e && e.body && e.body.message) || 'Could not load the lead score.';
        }
    }

    get score() {
        return this.card ? this.card.result.score : 0;
    }

    get grade() {
        return this.card ? this.card.result.grade : '';
    }

    get gradeClass() {
        return GRADE_CLASS[this.grade] || 'grade';
    }

    get ringStyle() {
        const pct = Math.max(0, Math.min(100, this.score));
        return `background: conic-gradient(#3b2a8f ${pct * 3.6}deg, #e9e6f7 0deg);`;
    }

    get reasons() {
        if (!this.card) {
            return [];
        }
        return this.card.result.reasons.map((r) => ({
            key: r.factor,
            text: `${r.points >= 0 ? '+' : ''}${r.points} ${r.reason}`,
            cls: r.points >= 0 ? 'chip chip_up' : 'chip chip_down'
        }));
    }

    get hasReasons() {
        return this.reasons.length > 0;
    }

    get nextBestAction() {
        return this.card ? this.card.result.nextBestAction : '';
    }

    get aiModeText() {
        return this.card ? `AI mode: ${this.card.aiMode}` : '';
    }

    showAi(label, result) {
        this.aiLabel = label;
        this.aiText = result.text;
        this.aiSubject = result.subject;
        this.aiSource = result.source;
        this.aiNote = result.fallbackReason ? `AI unavailable, used rules (${result.fallbackReason})` : '';
    }

    get sourceText() {
        return this.aiSource ? `Written by: ${this.aiSource}` : '';
    }

    async run(fn, label) {
        this.busy = true;
        try {
            const result = await fn();
            this.showAi(label, result);
        } catch (e) {
            this.error = (e && e.body && e.body.message) || 'Something went wrong.';
        } finally {
            this.busy = false;
        }
    }

    handleRescore() {
        this.busy = true;
        rescore({ leadId: this.recordId })
            .then((card) => {
                this.card = card;
            })
            .catch((e) => {
                this.error = (e && e.body && e.body.message) || 'Could not rescore.';
            })
            .finally(() => {
                this.busy = false;
            });
    }

    handleExplain() {
        return this.run(() => explain({ leadId: this.recordId }), 'Why this score');
    }

    handleDraftEmail() {
        return this.run(() => draft({ leadId: this.recordId, channel: 'Email' }), 'Draft first touch email (not sent)');
    }

    handleDraftSms() {
        return this.run(() => draft({ leadId: this.recordId, channel: 'SMS' }), 'Draft first touch text (not sent)');
    }
}
