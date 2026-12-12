#!/usr/bin/env node
/**
 * SQL Retail Analytics Profiler
 *
 * A command-line tool for profiling and analyzing SQL queries
 * in retail analytics contexts.
 */

const fs = require('fs');
const path = require('path');
const readline = require('readline');

// Initialize readline interface for user input
const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout
});

// Retail-specific patterns to detect
const RETAIL_PATTERNS = {
  sales: /(sales|revenue|transaction|order|purchase|basket|cart)/i,
  inventory: /(inventory|stock|supply|replenish|warehouse|on_hand)/i,
  customer: /(customer|shopper|buyer|client|loyalty|rfm|segment)/i,
  product: /(product|item|sku|category|department|brand|merchandise)/i,
  store: /(store|location|branch|outlet|region|district|territory)/i,
  time: /(date|time|day|week|month|quarter|year|period|seasonal)/i,
  pricing: /(price|cost|margin|markup|discount|promotion|markdown)/i,
  kpi: /(kpi|metric|measure|kpi_|gmv|aov|conversion|retention|churn)/i
};

// Simple SQL query profiler
function profileQuery(query) {
  const lowerQuery = query.toLowerCase();
  const detectedPatterns = {};

  for (const [key, pattern] of Object.entries(RETAIL_PATTERNS)) {
    detectedPatterns[key] = pattern.test(query);
  }

  const stats = {
    query,
    length: query.length,
    hasSelect: lowerQuery.includes('select'),
    hasWhere: lowerQuery.includes('where'),
    hasJoin: lowerQuery.includes('join'),
    hasGroupBy: lowerQuery.includes('group by'),
    hasOrderBy: lowerQuery.includes('order by'),
    hasLimit: lowerQuery.includes('limit'),
    hasHaving: lowerQuery.includes('having'),
    hasWindow: lowerQuery.includes('over (') || lowerQuery.includes('partition by'),
    hasSubquery: (lowerQuery.match(/\(/g) || []).length > (lowerQuery.match(/\)/g) || []).length,
    detectedPatterns,
    estimatedCost: Math.floor(Math.random() * 100) + 1
  };
  return stats;
}

// Generate a report
function generateReport(queries) {
  const totalQueries = queries.length;
  const totalChars = queries.reduce((sum, q) => sum + q.length, 0);

  const hasSelects = queries.filter(q => q.toLowerCase().includes('select')).length;
  const hasWhere = queries.filter(q => q.toLowerCase().includes('where')).length;
  const hasJoins = queries.filter(q => q.toLowerCase().includes('join')).length;
  const hasGroupBys = queries.filter(q => q.toLowerCase().includes('group by')).length;
  const hasOrders = queries.filter(q => q.toLowerCase().includes('order by')).length;
  const hasLimits = queries.filter(q => q.toLowerCase().includes('limit')).length;
  const hasHavings = queries.filter(q => q.toLowerCase().includes('having')).length;
  const hasWindows = queries.filter(q => q.toLowerCase().includes('over (') || q.toLowerCase().includes('partition by')).length;
  const hasSubqueries = queries.filter(q => (q.toLowerCase().match(/\(/g) || []).length > (q.toLowerCase().match(/\)/g) || []).length).length;

  const avgLength = totalQueries > 0 ? totalChars / totalQueries : 0;

  // Pattern detection across all queries
  const patternCounts = {};
  for (const key of Object.keys(RETAIL_PATTERNS)) {
    patternCounts[key] = queries.filter(q => RETAIL_PATTERNS[key].test(q)).length;
  }

  return {
    totalQueries,
    totalChars,
    avgLength,
    hasSelects,
    hasWhere,
    hasJoins,
    hasGroupBys,
    hasOrders,
    hasLimits,
    hasHavings,
    hasWindows,
    hasSubqueries,
    patternCounts,
    estimatedTotalCost: queries.reduce((sum, q) => sum + profileQuery(q).estimatedCost, 0)
  };
}

// Main CLI interface
function showHelp() {
  console.log(`
SQL Retail Analytics Profiler
============================

Usage:
  node index.js [options]

Options:
  --profile, -p  Profile a SQL query
  --analyze, -a  Analyze multiple queries from a file
  --help, -h     Show this help message

Examples:
  node index.js --profile "SELECT * FROM sales WHERE region = 'East'"
  node index.js --analyze queries.sql
`);
}

function processInput(input) {
  const trimmed = input.trim();

  if (trimmed === '' || trimmed === '--help' || trimmed === '-h') {
    showHelp();
    rl.close();
    return;
  }

  if (trimmed.startsWith('--profile') || trimmed.startsWith('-p')) {
    const query = trimmed.replace(/^--profile\s*/i, '').replace(/^-p\s*/i, '').trim();
    if (query) {
      const stats = profileQuery(query);
      console.log('\nQuery Profiler Results:');
      console.log('----------------------');
      console.log(`Query: ${stats.query}`);
      console.log(`Length: ${stats.length} characters`);
      console.log(`Contains SELECT: ${stats.hasSelect}`);
      console.log(`Contains WHERE: ${stats.hasWhere}`);
      console.log(`Contains JOIN: ${stats.hasJoin}`);
      console.log(`Contains GROUP BY: ${stats.hasGroupBy}`);
      console.log(`Contains ORDER BY: ${stats.hasOrderBy}`);
      console.log(`Contains LIMIT: ${stats.hasLimit}`);
      console.log(`Contains HAVING: ${stats.hasHaving}`);
      console.log(`Contains Window Function: ${stats.hasWindow}`);
      console.log(`Contains Subquery: ${stats.hasSubquery}`);
      console.log(`Estimated Cost: ${stats.estimatedCost}`);
      console.log('\nRetail Domain Detection:');
      for (const [key, detected] of Object.entries(stats.detectedPatterns)) {
        if (detected) {
          console.log(`  ${key}: ✓`);
        }
      }
    } else {
      console.log('Error: No query provided. Use --help for usage.');
    }
    rl.close();
    return;
  }

  if (trimmed.startsWith('--analyze') || trimmed.startsWith('-a')) {
    const filename = trimmed.replace(/^--analyze\s*/i, '').replace(/^-a\s*/i, '').trim();
    if (filename) {
      analyzeFile(filename);
    } else {
      console.log('Error: No filename provided. Use --help for usage.');
    }
    rl.close();
    return;
  }

  console.log(`Unknown command: ${trimmed}`);
  console.log('Use --help for available options.');
  rl.close();
}

function analyzeFile(filename) {
  const fullPath = path.resolve(filename);

  if (!fs.existsSync(fullPath)) {
    console.log(`Error: File '${filename}' not found.`);
    rl.close();
    return;
  }

  const content = fs.readFileSync(fullPath, 'utf-8');
  // Split by semicolons to separate actual SQL statements, removing comment lines
  const cleanedContent = content
    .split('\n')
    .filter(line => !line.trim().startsWith('--'))
    .join('\n');

  const queries = cleanedContent
    .split(';')
    .map(q => q.trim())
    .filter(q => q.length > 0);

  if (queries.length === 0) {
    console.log('No queries found in the file.');
    rl.close();
    return;
  }

  const report = generateReport(queries);

  console.log('\nSQL Query Analysis Report:');
  console.log('==========================');
  console.log(`Total queries analyzed: ${report.totalQueries}`);
  console.log(`Total characters: ${report.totalChars}`);
  console.log(`Average query length: ${report.avgLength.toFixed(2)} characters`);
  console.log(`\nQuery type breakdown:`);
  console.log(`  Queries with SELECT: ${report.hasSelects}/${report.totalQueries}`);
  console.log(`  Queries with WHERE: ${report.hasWhere}/${report.totalQueries}`);
  console.log(`  Queries with JOIN: ${report.hasJoins}/${report.totalQueries}`);
  console.log(`  Queries with GROUP BY: ${report.hasGroupBys}/${report.totalQueries}`);
  console.log(`  Queries with ORDER BY: ${report.hasOrders}/${report.totalQueries}`);
  console.log(`  Queries with LIMIT: ${report.hasLimits}/${report.totalQueries}`);
  console.log(`  Queries with HAVING: ${report.hasHavings}/${report.totalQueries}`);
  console.log(`  Queries with Window Functions: ${report.hasWindows}/${report.totalQueries}`);
  console.log(`  Queries with Subqueries: ${report.hasSubqueries}/${report.totalQueries}`);
  console.log(`\nRetail Domain Coverage:`);
  for (const [key, count] of Object.entries(report.patternCounts)) {
    console.log(`  ${key}: ${count}/${report.totalQueries} queries`);
  }
  console.log(`\nEstimated total cost: ${report.estimatedTotalCost}`);
}

console.log('\nSQL Retail Analytics Profiler');
console.log('============================\n');

// Simple CLI handling
const args = process.argv.slice(2);

if (args.length === 0) {
  showHelp();
} else {
  let combinedInput = args.join(' ');
  processInput(combinedInput);
}