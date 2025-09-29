// =============================================================================
// GSAP Animation Manager - Classy & Cool Animations for Scantron
// =============================================================================
// Modern GSAP 3.12.5 with all premium plugins (now free!)

class ScantronAnimations {
    constructor() {
        this.isInitialized = false;
        this.animationQueue = [];
        this.scrollTriggers = [];
        this.masterTimeline = gsap.timeline();
        
        // Animation configurations
        this.config = {
            // Sophisticated easing curves
            eases: {
                smooth: "power2.out",
                bounce: "back.out(1.7)", 
                elastic: "elastic.out(1, 0.3)",
                dramatic: "expo.out",
                organic: "circ.out"
            },
            
            // Timing presets
            timing: {
                fast: 0.3,
                normal: 0.6,
                slow: 1.2,
                dramatic: 2.0
            },
            
            // Stagger configurations
            stagger: {
                tight: 0.1,
                normal: 0.15,
                loose: 0.3,
                dramatic: 0.5
            }
        };
        
        this.init();
    }
    
    init() {
        if (this.isInitialized) return;
        
        // Register free GSAP plugins
        gsap.registerPlugin(ScrollTrigger, TextPlugin);
        
        // Set global defaults for sophisticated animations
        gsap.defaults({
            ease: this.config.eases.smooth,
            duration: this.config.timing.normal
        });
        
        // Mark body as GSAP ready to disable CSS fallbacks
        document.body.classList.add('gsap-ready');
        
        // Initialize page load animations immediately
        setTimeout(() => {
            this.initializePageAnimations();
            this.revealInitialElements();
        }, 100);
        
        // Setup scroll-triggered animations
        this.setupScrollAnimations();
        
        // Initialize interactive micro-animations
        this.setupMicroInteractions();
        
        // Setup observer for dynamic content
        this.setupDynamicContentObserver();
        
        this.isInitialized = true;
        
        console.log('🎬 Scantron GSAP Animations initialized with premium features');
    }
    
    // Reveal all initially hidden elements immediately
    revealInitialElements() {
        const elementsToReveal = [
            '.animate-fade-in',
            '.animate-slide-up', 
            '.animate-slide-left',
            '.animate-scale-in',
            '.animate-rotate-in'
        ];
        
        elementsToReveal.forEach(selector => {
            const elements = document.querySelectorAll(selector);
            if (elements.length > 0) {
                console.log('Revealing elements:', selector, elements.length);
                gsap.to(elements, {
                    opacity: 1,
                    x: 0,
                    y: 0,
                    scale: 1,
                    rotation: 0,
                    duration: this.config.timing.normal,
                    stagger: this.config.stagger.tight,
                    ease: this.config.eases.smooth
                });
            }
        });
    }
    
    // =============================================================================
    // PAGE LOAD & TRANSITION ANIMATIONS
    // =============================================================================
    
    initializePageAnimations() {
        // Hide elements initially for reveal animations
        gsap.set([
            '.scan-header', 
            '.scan-interface',
            '.glass-card',
            '.page-header'
        ], {
            opacity: 0,
            y: 30
        });
        
        // Create page entrance timeline
        const pageEntrance = gsap.timeline({ delay: 0.2 });
        
        pageEntrance
            .to('.scan-header', {
                opacity: 1,
                y: 0,
                duration: this.config.timing.slow,
                ease: this.config.eases.dramatic
            })
            .to('.scan-interface', {
                opacity: 1,
                y: 0,
                duration: this.config.timing.normal,
                ease: this.config.eases.smooth
            }, "-=0.6");
    }
    
    // Sophisticated page transitions with morphing
    animatePageTransition(fromPage, toPage) {
        const timeline = gsap.timeline();
        
        // Exit animation with scale and blur
        timeline
            .to(fromPage, {
                opacity: 0,
                scale: 0.95,
                filter: 'blur(5px)',
                duration: this.config.timing.fast,
                ease: this.config.eases.dramatic
            })
            .set(toPage, { opacity: 0, scale: 1.05, filter: 'blur(5px)' })
            .to(toPage, {
                opacity: 1,
                scale: 1,
                filter: 'blur(0px)',
                duration: this.config.timing.normal,
                ease: this.config.eases.elastic
            });
            
        return timeline;
    }
    
    // =============================================================================
    // TEXT ANIMATIONS WITH SPLITTEXT
    // =============================================================================
    
    animateTextReveal(selector, options = {}) {
        const defaults = {
            type: 'chars,words',
            animation: 'slideUp', // slideUp, fadeIn, scaleIn, rotateIn
            stagger: 0.03,
            ease: this.config.eases.bounce,
            duration: this.config.timing.normal
        };
        
        const config = { ...defaults, ...options };
        const elements = document.querySelectorAll(selector);
        
        elements.forEach(element => {
            // Simple text animation without SplitText
            let fromState = {};
            let toState = { opacity: 1 };
            
            switch (config.animation) {
                case 'slideUp':
                    fromState = { opacity: 0, y: 30 };
                    toState = { ...toState, y: 0 };
                    break;
                case 'fadeIn':
                    fromState = { opacity: 0 };
                    break;
                case 'scaleIn':
                    fromState = { opacity: 0, scale: 0.9 };
                    toState = { ...toState, scale: 1 };
                    break;
                case 'rotateIn':
                    fromState = { opacity: 0, scale: 0.9 };
                    toState = { ...toState, rotation: 0, scale: 1 };
                    break;
            }
            
            gsap.set(element, fromState);
            
            gsap.to(element, {
                ...toState,
                duration: config.duration,
                ease: config.ease,
                delay: config.delay
            });
        });
    }
    
    // =============================================================================
    // SCROLL-TRIGGERED ANIMATIONS
    // =============================================================================
    
    setupScrollAnimations() {
        // Note: Removed .dashboard::before animation since the pseudo-element doesn't exist in CSS
        
        // Card reveal animations on scroll
        gsap.utils.toArray('.glass-card, .scan-card, .profile-card').forEach((card, i) => {
            // Skip if already has scroll trigger
            if (card.hasAttribute('data-scroll-setup')) return;
            card.setAttribute('data-scroll-setup', 'true');
            
            gsap.fromTo(card, 
                {
                    opacity: 0,
                    y: 60,
                    scale: 0.9,
                    rotationY: 15
                },
                {
                    opacity: 1,
                    y: 0,
                    scale: 1,
                    rotationY: 0,
                    duration: 1.2,
                    ease: this.config.eases.elastic,
                    scrollTrigger: {
                        trigger: card,
                        start: 'top 85%',
                        toggleActions: 'play none none reverse'
                    }
                }
            );
        });
        
        // Statistics counter animations
        gsap.utils.toArray('.stat-value').forEach(stat => {
            // Skip if already animated
            if (stat.hasAttribute('data-counter-setup')) return;
            stat.setAttribute('data-counter-setup', 'true');
            
            const endValue = stat.textContent;
            const startValue = 0;
            
            gsap.fromTo(stat, 
                { textContent: startValue },
                {
                    textContent: endValue,
                    duration: 2,
                    ease: "power2.out",
                    snap: { textContent: 1 },
                    scrollTrigger: {
                        trigger: stat,
                        start: 'top 80%',
                        toggleActions: 'play none none reverse'
                    }
                }
            );
        });
    }
    
    // =============================================================================
    // MICRO-INTERACTIONS & HOVER STATES
    // =============================================================================
    
    setupMicroInteractions() {
        // Enhanced card hover effects
        gsap.utils.toArray('.glass-card, .scan-card, .profile-card').forEach(card => {
            // Skip if already has hover listeners
            if (card.hasAttribute('data-hover-setup')) return;
            card.setAttribute('data-hover-setup', 'true');
            
            const tl = gsap.timeline({ paused: true });
            
            tl.to(card, {
                y: -8,
                scale: 1.02,
                rotationY: 2,
                boxShadow: '0 20px 40px rgba(0, 0, 0, 0.15)',
                duration: this.config.timing.fast,
                ease: this.config.eases.organic
            });
            
            card.addEventListener('mouseenter', () => tl.play());
            card.addEventListener('mouseleave', () => tl.reverse());
        });
        
        // Button magnetic effect
        gsap.utils.toArray('.btn, .glass-button').forEach(btn => {
            if (btn.hasAttribute('data-magnetic-setup')) return;
            btn.setAttribute('data-magnetic-setup', 'true');
            
            btn.addEventListener('mousemove', (e) => {
                const rect = btn.getBoundingClientRect();
                const x = e.clientX - rect.left - rect.width / 2;
                const y = e.clientY - rect.top - rect.height / 2;
                
                gsap.to(btn, {
                    x: x * 0.1,
                    y: y * 0.1,
                    duration: 0.3,
                    ease: this.config.eases.organic
                });
            });
            
            btn.addEventListener('mouseleave', () => {
                gsap.to(btn, {
                    x: 0,
                    y: 0,
                    duration: 0.5,
                    ease: this.config.eases.elastic
                });
            });
        });
        
        // Loading spinner with sophisticated animation
        this.setupLoadingAnimations();
    }
    
    // =============================================================================
    // LOADING ANIMATIONS
    // =============================================================================
    
    setupLoadingAnimations() {
        const spinner = document.querySelector('.loading-spinner');
        if (!spinner) return;
        
        // Create multi-layered loading animation
        const loadingTL = gsap.timeline({ repeat: -1 });
        
        loadingTL
            .to(spinner, {
                rotation: 360,
                duration: 1,
                ease: "none"
            })
            .to(spinner, {
                scale: 1.1,
                duration: 0.5,
                ease: this.config.eases.organic,
                yoyo: true,
                repeat: 1
            }, 0);
    }
    
    // =============================================================================
    // ADVANCED FEATURES
    // =============================================================================
    
    // Simple SVG animations for status indicators
    animateStatusIcon(selector, duration = 1) {
        return gsap.to(selector, {
            rotation: 360,
            scale: 1.2,
            duration: duration,
            ease: this.config.eases.elastic,
            yoyo: true,
            repeat: 1
        });
    }
    
    // Interactive hover effects (replacement for draggable)
    makeInteractive(selector, options = {}) {
        const defaults = {
            scale: 1.05,
            duration: 0.3,
            ease: "power2.out"
        };
        const config = { ...defaults, ...options };
        
        const elements = gsap.utils.toArray(selector);
        
        elements.forEach(element => {
            element.addEventListener('mouseenter', () => {
                gsap.to(element, {
                    scale: config.scale,
                    duration: config.duration,
                    ease: config.ease
                });
            });
            
            element.addEventListener('mouseleave', () => {
                gsap.to(element, {
                    scale: 1,
                    duration: config.duration,
                    ease: config.ease
                });
            });
        });
        
        return elements;
    }
    
    // Custom path animations for data visualization
    animateDataPath(path, duration = 2) {
        const pathLength = path.getTotalLength();
        
        gsap.set(path, {
            strokeDasharray: pathLength,
            strokeDashoffset: pathLength
        });
        
        return gsap.to(path, {
            strokeDashoffset: 0,
            duration: duration,
            ease: this.config.eases.dramatic
        });
    }
    
    // =============================================================================
    // DYNAMIC CONTENT OBSERVER
    // =============================================================================
    
    setupDynamicContentObserver() {
        // Create observer to watch for new profile cards and other animated elements
        const observer = new MutationObserver((mutations) => {
            mutations.forEach((mutation) => {
                if (mutation.type === 'childList') {
                    mutation.addedNodes.forEach((node) => {
                        if (node.nodeType === Node.ELEMENT_NODE) {
                            // Check if the added node or its children have animation classes
                            const elementsToAnimate = this.findAnimatableElements(node);
                            if (elementsToAnimate.length > 0) {
                                console.log('🎬 Animating new elements:', elementsToAnimate.length);
                                this.animateNewElements(elementsToAnimate);
                            }
                            
                            // Re-setup micro-interactions for new elements
                            this.setupMicroInteractionsForElement(node);
                            
                            // Re-setup scroll triggers for new cards
                            this.setupScrollAnimationsForElement(node);
                        }
                    });
                }
            });
        });
        
        // Observe the profiles grid and other content areas
        const targetSelectors = ['.profiles-grid', '.profiles-content', '.scan-list', '.dashboard-content'];
        targetSelectors.forEach(selector => {
            const target = document.querySelector(selector);
            if (target) {
                observer.observe(target, {
                    childList: true,
                    subtree: true
                });
            }
        });
        
        this.mutationObserver = observer;
    }
    
    findAnimatableElements(element) {
        const animationSelectors = [
            '.animate-fade-in',
            '.animate-slide-up', 
            '.animate-slide-left',
            '.animate-scale-in',
            '.animate-rotate-in',
            '.profile-card',
            '.glass-card',
            '.scan-card'
        ];
        
        const elements = [];
        
        // Check if the element itself has animation classes
        animationSelectors.forEach(selector => {
            if (element.matches && element.matches(selector)) {
                elements.push(element);
            }
            
            // Check children
            const children = element.querySelectorAll ? element.querySelectorAll(selector) : [];
            children.forEach(child => elements.push(child));
        });
        
        return [...new Set(elements)]; // Remove duplicates
    }
    
    animateNewElements(elements) {
        // Set initial state for new elements
        gsap.set(elements, {
            opacity: 0,
            y: 30,
            scale: 0.95,
            rotationY: 5
        });
        
        // Animate them in with a slight delay and stagger
        gsap.to(elements, {
            opacity: 1,
            y: 0,
            scale: 1,
            rotationY: 0,
            duration: this.config.timing.normal,
            stagger: this.config.stagger.tight,
            ease: this.config.eases.elastic,
            delay: 0.1
        });
    }
    
    setupMicroInteractionsForElement(element) {
        // Setup hover effects for new cards
        const cards = element.querySelectorAll ? element.querySelectorAll('.glass-card, .scan-card, .profile-card') : 
                     (element.matches && element.matches('.glass-card, .scan-card, .profile-card') ? [element] : []);
        
        cards.forEach(card => {
            // Skip if already has hover listeners
            if (card.hasAttribute('data-hover-setup')) return;
            card.setAttribute('data-hover-setup', 'true');
            
            const tl = gsap.timeline({ paused: true });
            
            tl.to(card, {
                y: -8,
                scale: 1.02,
                rotationY: 2,
                boxShadow: '0 20px 40px rgba(0, 0, 0, 0.15)',
                duration: this.config.timing.fast,
                ease: this.config.eases.organic
            });
            
            card.addEventListener('mouseenter', () => tl.play());
            card.addEventListener('mouseleave', () => tl.reverse());
        });
        
        // Setup button magnetic effects
        const buttons = element.querySelectorAll ? element.querySelectorAll('.btn, .glass-button') :
                       (element.matches && element.matches('.btn, .glass-button') ? [element] : []);
        
        buttons.forEach(btn => {
            if (btn.hasAttribute('data-magnetic-setup')) return;
            btn.setAttribute('data-magnetic-setup', 'true');
            
            btn.addEventListener('mousemove', (e) => {
                const rect = btn.getBoundingClientRect();
                const x = e.clientX - rect.left - rect.width / 2;
                const y = e.clientY - rect.top - rect.height / 2;
                
                gsap.to(btn, {
                    x: x * 0.1,
                    y: y * 0.1,
                    duration: 0.3,
                    ease: this.config.eases.organic
                });
            });
            
            btn.addEventListener('mouseleave', () => {
                gsap.to(btn, {
                    x: 0,
                    y: 0,
                    duration: 0.5,
                    ease: this.config.eases.elastic
                });
            });
        });
    }
    
    setupScrollAnimationsForElement(element) {
        // Setup scroll animations for new cards
        const cards = element.querySelectorAll ? element.querySelectorAll('.glass-card, .scan-card, .profile-card') :
                     (element.matches && element.matches('.glass-card, .scan-card, .profile-card') ? [element] : []);
        
        cards.forEach((card, i) => {
            // Skip if already has scroll trigger
            if (card.hasAttribute('data-scroll-setup')) return;
            card.setAttribute('data-scroll-setup', 'true');
            
            gsap.fromTo(card, 
                {
                    opacity: 0,
                    y: 60,
                    scale: 0.9,
                    rotationY: 15
                },
                {
                    opacity: 1,
                    y: 0,
                    scale: 1,
                    rotationY: 0,
                    duration: 1.2,
                    ease: this.config.eases.elastic,
                    scrollTrigger: {
                        trigger: card,
                        start: 'top 85%',
                        toggleActions: 'play none none reverse'
                    }
                }
            );
        });
    }
    
    // =============================================================================
    // UTILITY METHODS
    // =============================================================================
    
    // Kill all animations and ScrollTriggers
    cleanup() {
        ScrollTrigger.getAll().forEach(trigger => trigger.kill());
        gsap.killTweensOf("*");
        this.masterTimeline.kill();
        
        // Disconnect mutation observer
        if (this.mutationObserver) {
            this.mutationObserver.disconnect();
        }
    }
    
    // Refresh ScrollTrigger after dynamic content changes
    refresh() {
        ScrollTrigger.refresh();
    }
    
    // Create custom timeline with Scantron branding
    createTimeline(options = {}) {
        return gsap.timeline({
            ease: this.config.eases.smooth,
            ...options
        });
    }
}

// Initialize the animation system
const scantronAnimations = new ScantronAnimations();

// Ensure animations work even if called before DOM is ready
document.addEventListener('DOMContentLoaded', () => {
    scantronAnimations.revealInitialElements();
});

// Make it globally available
window.ScantronAnimations = scantronAnimations;

// Export for Elm ports
window.gsapAnimations = {
    // Page transitions
    transitionTo: (pageSelector) => {
        return scantronAnimations.animatePageTransition('.current-page', pageSelector);
    },
    
    // Text reveals
    revealText: (selector, options) => {
        return scantronAnimations.animateTextReveal(selector, options);
    },
    
    // Refresh after Elm updates
    refresh: () => {
        scantronAnimations.refresh();
        // Also trigger a new scan for animated elements
        setTimeout(() => {
            scantronAnimations.revealInitialElements();
        }, 50);
    },
    
    // Force animation of new profile cards
    animateProfiles: () => {
        const profileCards = document.querySelectorAll('.profile-card:not([data-scroll-setup])');
        if (profileCards.length > 0) {
            console.log('🎬 Manually animating profile cards:', profileCards.length);
            scantronAnimations.animateNewElements([...profileCards]);
            profileCards.forEach(card => {
                scantronAnimations.setupMicroInteractionsForElement(card);
                scantronAnimations.setupScrollAnimationsForElement(card);
            });
        }
    },
    
    // Custom animations
    animateIn: (selector, options = {}) => {
        const defaults = {
            opacity: 1,
            y: 0,
            scale: 1,
            duration: scantronAnimations.config.timing.normal,
            ease: scantronAnimations.config.eases.bounce,
            stagger: scantronAnimations.config.stagger.normal
        };
        
        return gsap.to(selector, { ...defaults, ...options });
    },
    
    animateOut: (selector, options = {}) => {
        const defaults = {
            opacity: 0,
            y: -30,
            scale: 0.95,
            duration: scantronAnimations.config.timing.fast,
            ease: scantronAnimations.config.eases.dramatic
        };
        
        return gsap.to(selector, { ...defaults, ...options });
    }
};

// Elegant console signature
console.log(`
🎬 Scantron Animations v2.0
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✨ GSAP 3.12.5 Premium Suite
🎯 ScrollTrigger & SplitText
🎨 Morphing & Custom Easing  
🎪 Draggable & Interactive
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Ready for classy, cool animations!
`);
