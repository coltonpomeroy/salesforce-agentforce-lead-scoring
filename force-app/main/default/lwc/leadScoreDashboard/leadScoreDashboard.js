import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getDashboard from '@salesforce/apex/LeadScoreDashboardController.getDashboard';

const GRADE_COLORS = { A: '#2e844a', B: '#3b2a8f', C: '#dd7a01', D: '#747474' };

export default class LeadScoreDashboard extends NavigationMixin(LightningElement) {
    data;
    error;
    wiredResult;

    @wire(getDashboard)
    wired(result) {
        this.wiredResult = result;
        if (result.data) {
            this.data = result.data;
            this.error = undefined;
        } else if (result.error) {
            this.error = (result.error.body && result.error.body.message) || 'Could not load the dashboard.';
        }
    }

    get loading() {
        return !this.data && !this.error;
    }

    get kpis() {
        if (!this.data) {
            return [];
        }
        const a = this.data.grades.find((g) => g.label === 'A');
        const pctA = this.data.scored ? Math.round(((a ? a.count : 0) / this.data.scored) * 100) : 0;
        return [
            { key: 'scored', label: 'Scored open leads', value: String(this.data.scored) },
            {
                key: 'avg',
                label: 'Average score',
                value: this.data.averageScore === null || this.data.averageScore === undefined ? 'n/a' : String(this.data.averageScore)
            },
            { key: 'a', label: 'Grade A share', value: `${pctA}%` }
        ];
    }

    get gradeBar() {
        if (!this.data || !this.data.scored) {
            return [];
        }
        return this.data.grades
            .filter((g) => g.count > 0)
            .map((g) => ({
                key: g.label,
                text: `${g.label}: ${g.count}`,
                style: `width:${(g.count / this.data.scored) * 100}%;background:${GRADE_COLORS[g.label]}`
            }));
    }

    get histogram() {
        if (!this.data) {
            return [];
        }
        const max = Math.max(1, ...this.data.histogram.map((b) => b.count));
        return this.data.histogram.map((b, i) => ({
            key: `h${i}`,
            label: b.label,
            count: b.count,
            style: `height:${Math.round((b.count / max) * 100)}%`
        }));
    }

    get channels() {
        if (!this.data) {
            return [];
        }
        return [...this.data.byChannel]
            .sort((x, y) => y.average - x.average)
            .map((c) => ({ ...c, key: c.label, style: `width:${Math.max(3, c.average)}%`, text: `${c.average} avg, ${c.count} leads` }));
    }

    get hotLeads() {
        return this.data ? this.data.hotLeads.map((h) => ({ ...h, gradeStyle: `background:${GRADE_COLORS[h.grade] || '#747474'}` })) : [];
    }

    get hasLeads() {
        return this.data && this.data.scored > 0;
    }

    handleRefresh() {
        return refreshApex(this.wiredResult);
    }

    handleOpen(event) {
        event.preventDefault();
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: event.currentTarget.dataset.id, objectApiName: 'Lead', actionName: 'view' }
        });
    }
}
