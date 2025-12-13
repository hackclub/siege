import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = [
    "presentingMeeple",
    "meepleImage",
    "cosmeticsContainer",
    "dialogueBox",
    "dialogueText",
    "dialogueButtons",
    "summaryPanel",
    "summaryGrid",
    "copyPanel",
    "copyTextarea",
    "progressDots",
    "skipButton",
    "toast",
  ];

  static values = {
    stats: Object,
    cosmetics: Object,
    csrf: String,
    hasAmethyst: Boolean,
    amethystImage: String,
  };

  connect() {
    this.currentStep = 0;
    this.maxStepReached = 0;

    // Get stats from either window global or Stimulus value
    this.stats = window.wrappedStats || this.statsValue || {};
    this.cosmetics = window.presenterCosmetics || this.cosmeticsValue || {};
    this.hasAmethyst = this.hasAmethystValue || false;
    this.amethystClaimed = this.hasAmethyst;

    // If user already has amethyst, they've seen everything before
    if (this.hasAmethyst) {
      this.maxStepReached = this.buildSteps().length - 1;
    }

    // Validate that stats loaded correctly
    if (!this.stats || !this.stats.user_name) {
      console.error("Wrapped stats not loaded correctly:", this.stats);
      this.stats = {
        user_name: "Adventurer",
        total_projects: 0,
        total_hours: 0,
        hours_rank: 1,
        total_peer_users: 1,
        total_coins_earned: 0,
        coins_rank: 1,
        meeple_color: "blue",
      };
    }

    this.totalSteps = this.buildSteps().length;
    this.renderProgressDots();
    this.showStep(0);
  }

  buildSteps() {
    const stats = this.stats;
    const steps = [];

    // Step 0: Introduction
    steps.push({
      presenter: "royal_advisor",
      message: `My liege, <span class="stat-highlight">${stats.user_name}</span>! Welcome back! It's time for us to look back at your journey through the siege.`,
      buttons: [{ text: "Get Started", action: "next" }],
    });

    // Step 1: Projects & Hours
    const hoursMessage = this.buildHoursMessage(stats);
    steps.push({
      presenter: "time_keeper",
      message: hoursMessage,
      buttons: [{ text: "Continue", action: "next" }],

      countUp: ["total_projects", "total_hours", "hours_rank"],
    });

    // Step 2: Most Loved Project (if exists)
    if (stats.most_loved_project) {
      steps.push({
        presenter: "star_judge",
        message: this.buildMostLovedMessage(stats),
        buttons: [{ text: "Continue", action: "next" }],

        countUp: ["total_multiplier", "percentile"],
      });
    }

    // Step 3: Most Time Invested (if exists)
    if (stats.most_time_invested_project) {
      steps.push({
        presenter: "builder",
        message: this.buildMostTimeMessage(stats),
        buttons: [{ text: "Continue", action: "next" }],

        countUp: ["invested_hours"],
      });
    }

    // Step 4: Highest Earning (if exists)
    if (stats.highest_earning_project) {
      steps.push({
        presenter: "treasurer",
        message: this.buildHighestEarningMessage(stats),
        buttons: [{ text: "Continue", action: "next" }],

        countUp: ["earned_coins"],
      });
    }

    // Step 5: Total Coins
    const lastPresenter = steps.length > 0 ? steps[steps.length - 1].presenter : null;
    steps.push({
      presenter: lastPresenter === "treasurer" ? "royal_advisor" : "treasurer",
      message: this.buildTotalCoinsMessage(stats),
      buttons: [{ text: "Continue", action: "next" }],

      countUp: ["total_coins", "coins_rank"],
    });

    // Step 6: Voting Participation
    if (
      stats.voting_participation &&
      stats.voting_participation.projects_voted_on > 0
    ) {
      steps.push({
        presenter: "scribe",
        message: this.buildVotingMessage(stats),
        buttons: [{ text: "Continue", action: "next" }],
      });
    }

    // Step 7: Streak & Patterns
    if (stats.coding_streak && stats.coding_streak.days > 1) {
      steps.push({
        presenter: "calendar_keeper",
        message: this.buildStreakMessage(stats),
        buttons: [{ text: "Continue", action: "next" }],
      });
    }

    // Step 8: Favorite Day
    if (stats.favorite_day) {
      const prevPresenter = steps.length > 0 ? steps[steps.length - 1].presenter : null;
      steps.push({
        presenter: prevPresenter === "calendar_keeper" ? "time_keeper" : "calendar_keeper",
        message: this.buildFavoriteDayMessage(stats),
        buttons: [{ text: "Continue", action: "next" }],
      });
    }

    // Step 9: Week over week growth (conditional)
    if (stats.week_over_week_growth) {
      steps.push({
        presenter: "time_keeper",
        message: this.buildGrowthMessage(stats),
        buttons: [{ text: "Continue", action: "next" }],
      });
    }

    // Step 10: Referrals (conditional)
    if (stats.referral_count && stats.referral_count.count > 0) {
      steps.push({
        presenter: "royal_advisor",
        message: this.buildReferralMessage(stats),
        buttons: [{ text: "Continue", action: "next" }],
      });
    }

    // Amethyst Reward Step (only if user doesn't have it yet)
    if (!this.hasAmethyst) {
      steps.push({
        presenter: "treasurer",
        message: this.buildAmethystMessage(),
        buttons: [
          { text: "Accept Amethyst", action: "claimAmethyst", primary: true },
        ],

        isAmethystStep: true,
      });
    }

    // Final Step: Summary
    steps.push({
      presenter: "royal_advisor",
      message: `What a magnificent journey, my liege! Here's a complete summary of everything you accomplished during the siege.`,
      buttons: [{ text: "View Summary", action: "showSummary" }],
    });

    return steps;
  }

  buildAmethystMessage() {
    const amethystImg = this.amethystImageValue || "/assets/amethyst.webp";
    return `
      <span>Hey, while you're here I found this pretty looking <span class="stat-highlight">Amethyst</span> on the ground. Thought you might like it :D</span>
      <div class="amethyst-reward">
        <img src="${amethystImg}" alt="Amethyst">
      </div>
    `;
  }

  buildHoursMessage(stats) {
    let msg = `Over the course of the siege, you created <span class="stat-number" data-count="total_projects">${
      stats.total_projects
    }</span> project${stats.total_projects !== 1 ? "s" : ""}, `;
    msg += `spending a total of <span class="stat-number" data-count="total_hours">${stats.total_hours}</span> hours coding. `;

    if (stats.total_hours > 250) {
      msg += `<br><br>wow that's a crazy amount of time... you really did 2.5 sieges... `;
    } else if (stats.total_hours > 200) {
      msg += `<br><br>woah you did like a double siege! `;
    } else if (stats.total_hours > 150) {
      msg += `<br><br>jeez that's a lot of time! `;
    }

    const peerCount = stats.total_peer_users || stats.total_working_users;
    if (stats.hours_rank && peerCount) {
      msg += `You're ranked <span class="stat-number" data-count="hours_rank">#${stats.hours_rank}</span> out of <span class="stat-number">${peerCount}</span> siegers for time spent!`;
    }

    return msg;
  }

  buildMostLovedMessage(stats) {
    const p = stats.most_loved_project;
    const multiplier = parseFloat(p.total_multiplier).toFixed(1);
    let msg = `Your most loved project was <span class="stat-highlight">${p.name}</span>. `;
    msg += `It earned a total multiplier of <span class="stat-number" data-count="total_multiplier" data-decimals="1">${multiplier}x</span>! `;
    
    if (p.average_multiplier && !isNaN(p.average_multiplier)) {
      const avgMultiplier = parseFloat(p.average_multiplier).toFixed(1);
      msg += `Your average multiplier across all projects was <span class="stat-number">${avgMultiplier}x</span>. `;
    }

    if (p.percentile >= 90) {
      msg += `<br><br>That puts your best project in the <span class="stat-highlight">top ${
        100 - p.percentile
      }%</span> of all projects! Legendary!`;
    } else if (p.percentile >= 75) {
      msg += `<br><br>That's better than <span class="stat-number">${p.percentile}%</span> of all projects! Impressive!`;
    } else {
      msg += `<br><br>That's better than <span class="stat-number">${p.percentile}%</span> of projects!`;
    }

    return msg;
  }

  buildMostTimeMessage(stats) {
    const p = stats.most_time_invested_project;
    let msg = `The project you invested the most time in was <span class="stat-highlight">${p.name}</span>. `;
    msg += `You spent a whopping <span class="stat-number" data-count="invested_hours">${p.hours}</span> hours on it! `;

    if (p.percentile >= 80) {
      msg += `<br><br>That puts it in the <span class="stat-highlight">top ${
        100 - p.percentile
      }%</span> of projects by time invested!`;
    } else if (p.percentile) {
      msg += `<br><br>That's more time than <span class="stat-number">${p.percentile}%</span> of projects!`;
    }

    return msg;
  }

  buildHighestEarningMessage(stats) {
    const p = stats.highest_earning_project;
    let msg = `The project that earned you the most was <span class="stat-highlight">${p.name}</span>. `;
    msg += `You earned a whole <span class="stat-number" data-count="earned_coins">${p.coins}</span> coins from it! `;

    if (p.percentile >= 80) {
      msg += `<br><br>That makes it a <span class="stat-highlight">top ${
        100 - p.percentile
      }%</span> earner among all projects!`;
    } else if (p.percentile) {
      msg += `<br><br>That's more than <span class="stat-number">${p.percentile}%</span> of projects earned!`;
    }

    return msg;
  }

  buildTotalCoinsMessage(stats) {
    let msg = `All those coins really added up! You earned a total of <span class="stat-number" data-count="total_coins">${stats.total_coins_earned}</span> coins over the course of the siege. `;

    const peerCount = stats.total_peer_users || stats.total_working_users;
    if (stats.coins_rank && peerCount) {
      if (stats.coins_rank <= 10) {
        msg += `<br><br>That puts you at rank <span class="stat-highlight">#${stats.coins_rank}</span> out of ${peerCount}! You're one of the top earners!`;
      } else if (stats.coins_rank <= 50) {
        msg += `<br><br>That puts you at rank <span class="stat-number">#${stats.coins_rank}</span> out of ${peerCount}! Well done!`;
      } else {
        msg += `<br><br>You're ranked <span class="stat-number">#${stats.coins_rank}</span> out of ${peerCount} for total value earned!`;
      }
    }

    return msg;
  }

  buildVotingMessage(stats) {
    const v = stats.voting_participation;
    let msg = `You really did your part participating in the democratic process, looking at <span class="stat-number">${v.projects_voted_on}</span> projects `;
    msg += `over <span class="stat-number">${
      v.ballots_submitted
    }</span> voting session${v.ballots_submitted !== 1 ? "s" : ""}! `;

    if (v.projects_voted_on >= 20) {
      msg += `<br><br>A true judge of the realm! Your voice shaped the fate of many projects.`;
    } else if (v.projects_voted_on >= 10) {
      msg += `<br><br>Your votes helped determine the worth of your fellow siegers' creations!`;
    }

    return msg;
  }

  buildStreakMessage(stats) {
    const s = stats.coding_streak;
    let msg = `Your longest coding streak was <span class="stat-number">${s.days}</span> days in a row! `;

    if (s.days > 30) {
      msg += `<br><br>More than a month of coding?! You're an absolute machine!`;
    } else if (s.days === 30) {
      msg += `<br><br>A whole month of coding?! You're an absolute machine!`;
    } else if (s.days > 21) {
      msg += `<br><br>More than three weeks straight! That's legendary dedication!`;
    } else if (s.days === 21) {
      msg += `<br><br>Three weeks straight! That's legendary dedication!`;
    } else if (s.days > 14) {
      msg += `<br><br>More than two weeks of consistent coding! You're unstoppable!`;
    } else if (s.days === 14) {
      msg += `<br><br>Two weeks of consistent coding! You're unstoppable!`;
    } else if (s.days > 7) {
      msg += `<br><br>More than a week of consistent coding! That's dedication!`;
    } else if (s.days === 7) {
      msg += `<br><br>A whole week of consistent coding! That's dedication!`;
    }

    return msg;
  }

  buildFavoriteDayMessage(stats) {
    const f = stats.favorite_day;
    let msg = `Your favorite day to code was <span class="stat-highlight">${f.day}</span>! `;
    msg += `You coded on ${f.count} different ${f.day}s during the siege. `;

    const funMessages = {
      Monday: "Wow you really started the week off right!",
      Tuesday: "I love tuesdays :>",
      Wednesday: "Making the most of the most mid day!",
      Thursday: "How were you productive on thursdays...",
      Friday: "The perfect way to start the weekend :D",
      Saturday: "Making the most of the weekend!",
      Sunday: "A true procrastinator...",
    };

    if (funMessages[f.day]) {
      msg += `<br><br>${funMessages[f.day]}`;
    }

    return msg;
  }

  buildGrowthMessage(stats) {
    const g = stats.week_over_week_growth;
    let msg = `Your coding hours grew <span class="stat-number">${g.growth_percent}%</span> from Week ${g.first_week} to Week ${g.last_week}! `;

    if (g.growth_percent >= 100) {
      msg += `<br><br>You more than doubled your output! Incredible improvement!`;
    } else if (g.growth_percent >= 50) {
      msg += `<br><br>That's some serious growth! You really hit your stride!`;
    } else {
      msg += `<br><br>Steady improvement throughout the siege!`;
    }

    return msg;
  }

  buildReferralMessage(stats) {
    const count = stats.referral_count.count;
    let msg = `You brought <span class="stat-number">${count}</span> friend${
      count !== 1 ? "s" : ""
    } to join the siege! `;

    if (count >= 5) {
      msg += `<br><br>A true recruiter! You've built your own army!`;
    } else if (count >= 3) {
      msg += `<br><br>Rally the troops! Thanks for spreading the word!`;
    } else {
      msg += `<br><br>Every builder counts! Thanks for the referral${
        count !== 1 ? "s" : ""
      }!`;
    }

    return msg;
  }

  async showStep(stepIndex) {
    const steps = this.buildSteps();
    if (stepIndex >= steps.length) return;

    this.currentStep = stepIndex;

    // Track the furthest step we've reached
    if (stepIndex > this.maxStepReached) {
      this.maxStepReached = stepIndex;
    }

    const step = steps[stepIndex];

    this.updateProgressDots();

    // Hide dialogue first
    this.dialogueBoxTarget.setAttribute("data-visible", "false");

    // Exit current meeple if speaking
    if (this.presentingMeepleTarget.getAttribute("data-state") === "speaking") {
      await this.exitMeeple();
    }

    // Animate new presenter in
    await this.animateMeeple(step.presenter);

    // Show dialogue with message
    this.showDialogue(step.message, step.buttons);

    // Trigger count-up animations
    if (step.countUp) {
      this.animateCountUps();
    }
  }

  async animateMeeple(presenterKey) {
    const presenter = this.cosmetics[presenterKey];
    if (!presenter) {
      console.warn(`Unknown presenter: ${presenterKey}`);
      return;
    }

    // Ensure meeple is off-screen before changing appearance
    this.presentingMeepleTarget.setAttribute("data-state", "idle");

    // Clear cosmetics container
    this.cosmeticsContainerTarget.innerHTML = "";

    // Determine the new image URL
    let newImageUrl;
    if (presenter.full_image) {
      newImageUrl = presenter.full_image;
    } else {
      // Use the meeple assets lookup with correct fingerprinted URLs
      newImageUrl =
        window.meepleAssets?.[presenter.color] ||
        `/assets/meeple/meeple-${presenter.color}.png`;
    }

    // Preload the main meeple image before animating
    await this.preloadImage(newImageUrl);
    this.meepleImageTarget.src = newImageUrl;

    // Add and preload cosmetics if not using full image
    if (
      !presenter.full_image &&
      presenter.cosmetics &&
      presenter.cosmetics.length > 0
    ) {
      const cosmeticPromises = presenter.cosmetics.map(async (cosmetic) => {
        if (cosmetic.image_url) {
          await this.preloadImage(cosmetic.image_url);
          const img = document.createElement("img");
          img.src = cosmetic.image_url;
          img.alt = cosmetic.name;
          img.style.cssText =
            "position: absolute; top: 0; left: 0; width: 100%; height: 100%; object-fit: contain;";
          this.cosmeticsContainerTarget.appendChild(img);
        }
      });
      await Promise.all(cosmeticPromises);
    }

    // Small delay to ensure DOM updates before animation
    await new Promise((r) => setTimeout(r, 50));

    // Trigger walk-in animation
    this.presentingMeepleTarget.setAttribute("data-state", "entering");

    return new Promise((resolve) => {
      setTimeout(() => {
        this.presentingMeepleTarget.setAttribute("data-state", "speaking");
        resolve();
      }, 2000);
    });
  }

  preloadImage(src) {
    return new Promise((resolve) => {
      const img = new Image();
      img.onload = () => resolve();
      img.onerror = () => resolve(); // Resolve even on error to not block
      img.src = src;
    });
  }

  async exitMeeple() {
    this.presentingMeepleTarget.setAttribute("data-state", "exiting");

    return new Promise((resolve) => {
      setTimeout(() => {
        this.presentingMeepleTarget.setAttribute("data-state", "idle");
        resolve();
      }, 1000);
    });
  }

  showDialogue(message, buttons) {
    this.dialogueTextTarget.innerHTML = message;
    this.dialogueButtonsTarget.innerHTML = "";

    buttons.forEach((btn) => {
      const button = document.createElement("button");
      button.className = btn.primary ? "btn btn-primary" : "btn";
      button.textContent = btn.text;

      if (btn.action === "next") {
        button.addEventListener("click", () => this.nextStep());
      } else if (btn.action === "showSummary") {
        button.className = "btn btn-primary";
        button.addEventListener("click", () => this.showSummary());
      } else if (btn.action === "claimAmethyst") {
        button.addEventListener("click", () => this.claimAmethyst(button));
      } else if (typeof btn.action === "function") {
        button.addEventListener("click", btn.action);
      }

      this.dialogueButtonsTarget.appendChild(button);
    });

    this.dialogueBoxTarget.setAttribute("data-visible", "true");
  }

  async nextStep() {
    this.dialogueBoxTarget.setAttribute("data-visible", "false");
    await this.exitMeeple();

    setTimeout(() => {
      this.showStep(this.currentStep + 1);
    }, 500);
  }

  renderProgressDots() {
    const steps = this.buildSteps();
    this.progressDotsTarget.innerHTML = "";

    steps.forEach((_, index) => {
      const dot = document.createElement("div");
      dot.className = "progress-dot";
      dot.dataset.step = index;
      dot.addEventListener("click", () => this.goToStep(index));
      this.progressDotsTarget.appendChild(dot);
    });
  }

  async goToStep(stepIndex) {
    // Only allow navigating to steps we've already reached
    if (stepIndex > this.maxStepReached) return;
    if (stepIndex === this.currentStep) return;

    // Hide summary panel if visible
    this.summaryPanelTarget.setAttribute("data-visible", "false");

    // Hide dialogue first
    this.dialogueBoxTarget.setAttribute("data-visible", "false");

    // Exit current meeple if speaking
    if (this.presentingMeepleTarget.getAttribute("data-state") === "speaking") {
      await this.exitMeeple();
    }

    // Navigate to the step
    setTimeout(() => {
      this.showStep(stepIndex);
    }, 500);
  }

  updateProgressDots() {
    const dots = this.progressDotsTarget.querySelectorAll(".progress-dot");
    dots.forEach((dot, index) => {
      dot.classList.remove("active", "visited", "clickable");

      if (index === this.currentStep) {
        dot.classList.add("active");
      } else if (index <= this.maxStepReached) {
        // Steps we've already visited (can navigate to these)
        dot.classList.add("visited", "clickable");
      }
      // Future steps (index > maxStepReached) get no extra classes - not clickable
    });
  }

  animateCountUps() {
    const elements = this.dialogueTextTarget.querySelectorAll("[data-count]");
    elements.forEach((el) => {
      const finalValue = parseFloat(el.textContent.replace(/[^0-9.-]/g, ""));
      const suffix = el.textContent.replace(/[0-9.-]/g, "");
      const decimals = el.dataset.decimals ? parseInt(el.dataset.decimals) : null;
      const duration = 1500;
      const startTime = performance.now();

      const animate = (currentTime) => {
        const elapsed = currentTime - startTime;
        const progress = Math.min(elapsed / duration, 1);

        // Ease out cubic
        const eased = 1 - Math.pow(1 - progress, 3);
        const currentValue = finalValue * eased;

        if (decimals !== null) {
          el.textContent = currentValue.toFixed(decimals) + suffix;
        } else if (Number.isInteger(finalValue)) {
          el.textContent = Math.round(currentValue) + suffix;
        } else {
          el.textContent = currentValue.toFixed(1) + suffix;
        }

        if (progress < 1) {
          requestAnimationFrame(animate);
        } else {
          if (decimals !== null) {
            el.textContent = finalValue.toFixed(decimals) + suffix;
          } else {
            el.textContent = finalValue + suffix;
          }
        }
      };

      el.textContent = (decimals !== null ? "0." + "0".repeat(decimals) : "0") + suffix;
      requestAnimationFrame(animate);
    });
  }

  showSummary() {
    this.dialogueBoxTarget.setAttribute("data-visible", "false");
    this.renderSummaryGrid();
    this.summaryPanelTarget.setAttribute("data-visible", "true");
  }

  renderSummaryGrid() {
    const stats = this.stats;
    const cards = [];

    // Featured: The Journey (spans 2 columns)
    const peerCount = stats.total_peer_users || stats.total_working_users;
    
    cards.push({
      title: "The Journey",
      value: `${stats.total_projects} project${stats.total_projects !== 1 ? 's' : ''} built over ${stats.total_hours} hours`,
      detail: `Ranked #${stats.hours_rank} of ${peerCount} siegers`,
      featured: true,
    });

    cards.push({
      title: "Treasury",
      value: `${stats.total_coins_earned} coins`,
      detail: `Rank #${stats.coins_rank} of ${peerCount}`,
    });

    // Streak
    if (stats.coding_streak && stats.coding_streak.days > 1) {
      cards.push({
        title: "Longest Streak",
        value: `${stats.coding_streak.days} days`,
        detail: "Consecutive coding days",
      });
    } else {
      // Placeholder if no streak
      cards.push({
        title: "Favorite Day",
        value: stats.favorite_day ? stats.favorite_day.day : "Every day",
        detail: stats.favorite_day ? `${stats.favorite_day.count} coding sessions` : "You coded whenever you could",
      });
    }

    // Most Loved
    if (stats.most_loved_project) {
      cards.push({
        title: "Most Loved Project",
        value: stats.most_loved_project.name,
        detail: `${stats.most_loved_project.total_multiplier}x multiplier · Top ${100 - stats.most_loved_project.percentile}%`,
      });
    }

    // Most Time
    if (stats.most_time_invested_project) {
      cards.push({
        title: "Labor of Love",
        value: stats.most_time_invested_project.name,
        detail: `${stats.most_time_invested_project.hours} hours invested`,
      });
    }

    // Highest Earning
    if (stats.highest_earning_project) {
      cards.push({
        title: "Top Earner",
        value: stats.highest_earning_project.name,
        detail: `${stats.highest_earning_project.coins} coins earned`,
      });
    }

    // Voting
    if (stats.voting_participation && stats.voting_participation.projects_voted_on > 0) {
      cards.push({
        title: "Democratic Duty",
        value: `${stats.voting_participation.projects_voted_on} projects reviewed`,
        detail: `Across ${stats.voting_participation.ballots_submitted} voting session${stats.voting_participation.ballots_submitted !== 1 ? 's' : ''}`,
      });
    }

    // Favorite Day (if we have streak, show this separately)
    if (stats.favorite_day && stats.coding_streak && stats.coding_streak.days > 1) {
      cards.push({
        title: "Favorite Day",
        value: stats.favorite_day.day,
        detail: `${stats.favorite_day.count} coding sessions`,
      });
    }

    // Render cards
    this.summaryGridTarget.innerHTML = cards
      .map(
        (card) => `
      <div class="summary-card${card.featured ? ' featured' : ''}">
        <h3>${card.title}</h3>
        <div class="stat-value">${card.value}</div>
        <div class="stat-detail">${card.detail}</div>
      </div>
    `
      )
      .join("");
  }

  closeSummary() {
    this.summaryPanelTarget.setAttribute("data-visible", "false");
    this.dialogueBoxTarget.setAttribute("data-visible", "true");
  }

  async copyAsImage() {
    const button = this.summaryPanelTarget.querySelector('[data-action="click->wrapped#copyAsImage"]');
    const originalText = button.textContent;
    button.disabled = true;
    button.textContent = "Capturing...";

    try {
      const actionsDiv = this.summaryPanelTarget.querySelector('.summary-actions');
      actionsDiv.style.display = 'none';

      const panel = this.summaryPanelTarget;
      
      // Scroll to top before capturing
      panel.scrollTop = 0;
      
      const originalStyles = {
        position: panel.style.position,
        top: panel.style.top,
        left: panel.style.left,
        transform: panel.style.transform,
        maxHeight: panel.style.maxHeight,
        overflow: panel.style.overflow,
        height: panel.style.height,
      };
      
      // Remove constraints so full content is captured
      panel.style.position = 'relative';
      panel.style.top = 'auto';
      panel.style.left = 'auto';
      panel.style.transform = 'none';
      panel.style.maxHeight = 'none';
      panel.style.overflow = 'visible';
      panel.style.height = 'auto';

      const canvas = await html2canvas(panel, {
        backgroundColor: '#f5f0e6',
        scale: 2,
        logging: false,
        useCORS: true,
        scrollY: -window.scrollY,
        windowHeight: panel.scrollHeight,
      });

      // Restore original styles
      panel.style.position = originalStyles.position;
      panel.style.top = originalStyles.top;
      panel.style.left = originalStyles.left;
      panel.style.transform = originalStyles.transform;
      panel.style.maxHeight = originalStyles.maxHeight;
      panel.style.overflow = originalStyles.overflow;
      panel.style.height = originalStyles.height;

      actionsDiv.style.display = 'flex';

      const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/png'));

      await navigator.clipboard.write([
        new ClipboardItem({ 'image/png': blob })
      ]);

      this.showToast("Image copied to clipboard!");
    } catch (error) {
      console.error("Error copying as image:", error);
      
      const actionsDiv = this.summaryPanelTarget.querySelector('.summary-actions');
      if (actionsDiv) actionsDiv.style.display = 'flex';
      
      this.showToast("Failed to copy image. Try using a screenshot instead.");
    } finally {
      button.disabled = false;
      button.textContent = originalText;
    }
  }

  showCopyPanel() {
    const text = this.buildCopyText();
    this.copyTextareaTarget.value = text;
    this.copyPanelTarget.setAttribute("data-visible", "true");
  }

  closeCopyPanel() {
    this.copyPanelTarget.setAttribute("data-visible", "false");
  }

  buildCopyText() {
    const stats = this.stats;
    const peerCount = stats.total_peer_users || stats.total_working_users;
    const lines = [
      "+-------------------------------------------------+",
      "|                                                 |",
      "|              S I E G E   W R A P P E D          |",
      "|                                                 |",
      "+-------------------------------------------------+",
      "",
      `  ${stats.user_name}'s Journey Through the Siege`,
      "",
      "  .------------------------------------------.",
      "  |  THE NUMBERS                             |",
      "  '------------------------------------------'",
      "",
      `      Projects Built ............ ${stats.total_projects}`,
      `      Hours Coded ............... ${stats.total_hours}h`,
      `      Hours Rank ................ #${stats.hours_rank} of ${peerCount}`,
      `      Total Coins ............... ${stats.total_coins_earned}`,
      `      Coins Rank ................ #${stats.coins_rank} of ${peerCount}`,
      "",
    ];

    if (stats.most_loved_project || stats.most_time_invested_project || stats.highest_earning_project) {
      lines.push("  .------------------------------------------.");
      lines.push("  |  NOTABLE PROJECTS                        |");
      lines.push("  '------------------------------------------'");
      lines.push("");
    }

    if (stats.most_loved_project) {
      lines.push(`      Most Loved: "${stats.most_loved_project.name}"`);
      lines.push(`                  ${stats.most_loved_project.total_multiplier}x multiplier | Top ${100 - stats.most_loved_project.percentile}%`);
      lines.push("");
    }

    if (stats.most_time_invested_project) {
      lines.push(`      Most Time:  "${stats.most_time_invested_project.name}"`);
      lines.push(`                  ${stats.most_time_invested_project.hours} hours invested`);
      lines.push("");
    }

    if (stats.highest_earning_project) {
      lines.push(`      Top Earner: "${stats.highest_earning_project.name}"`);
      lines.push(`                  ${stats.highest_earning_project.coins} coins earned`);
      lines.push("");
    }

    const hasExtras = (stats.coding_streak && stats.coding_streak.days > 1) || 
                      stats.favorite_day || 
                      (stats.voting_participation && stats.voting_participation.projects_voted_on > 0);

    if (hasExtras) {
      lines.push("  .------------------------------------------.");
      lines.push("  |  BONUS STATS                             |");
      lines.push("  '------------------------------------------'");
      lines.push("");
    }

    if (stats.coding_streak && stats.coding_streak.days > 1) {
      lines.push(`      Longest Streak ............ ${stats.coding_streak.days} days`);
    }

    if (stats.favorite_day) {
      lines.push(`      Favorite Day .............. ${stats.favorite_day.day}`);
    }

    if (stats.voting_participation && stats.voting_participation.projects_voted_on > 0) {
      lines.push(`      Projects Voted On ......... ${stats.voting_participation.projects_voted_on}`);
    }

    lines.push("");
    lines.push("+-------------------------------------------------+");
    lines.push("|                 siege.hackclub.com              |");
    lines.push("+-------------------------------------------------+");

    return lines.join("\n");
  }

  async copyToClipboard() {
    try {
      await navigator.clipboard.writeText(this.copyTextareaTarget.value);
      this.showToast("Copied to clipboard!");
    } catch (err) {
      // Fallback for older browsers
      this.copyTextareaTarget.select();
      document.execCommand("copy");
      this.showToast("Copied to clipboard!");
    }
  }

  async claimAmethyst(button) {
    const originalText = button.textContent;
    button.disabled = true;
    button.textContent = "Claiming...";

    try {
      const response = await fetch("/wrapped/claim_amethyst", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token":
            this.csrfValue ||
            document.querySelector('meta[name="csrf-token"]').content,
        },
      });

      const data = await response.json();

      if (data.success || data.already_claimed) {
        this.amethystClaimed = true;

        // Wait a moment then proceed to next step (summary)
        setTimeout(() => {
          this.dialogueBoxTarget.setAttribute("data-visible", "false");
          this.showStep(this.currentStep + 1);
        }, 1500);
      } else {
        this.showToast(data.error || "Failed to claim amethyst");
        button.disabled = false;
        button.textContent = originalText;
      }
    } catch (error) {
      console.error("Error claiming amethyst:", error);
      this.showToast("Failed to claim amethyst. Please try again.");
      button.disabled = false;
      button.textContent = originalText;
    }
  }

  async skipToSummary() {
    this.dialogueBoxTarget.setAttribute("data-visible", "false");

    if (this.presentingMeepleTarget.getAttribute("data-state") === "speaking") {
      await this.exitMeeple();
    }

    const steps = this.buildSteps();
    const summaryStepIndex = steps.length - 1;

    this.currentStep = summaryStepIndex;
    this.updateProgressDots();

    setTimeout(() => {
      this.showStep(summaryStepIndex);
    }, 500);
  }

  showToast(message) {
    this.toastTarget.textContent = message;
    this.toastTarget.classList.add("show");

    setTimeout(() => {
      this.toastTarget.classList.remove("show");
    }, 3000);
  }
}
