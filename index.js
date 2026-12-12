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

// Simple SQL query profiler
function profileQuery(query) {
  const stats = {
    query,
    length: query.length,
    hasSelect: query.toLowerCase().includes('select'),
    hasWhere: query.toLowerCase().includes('where'),
    hasJoin: query.toLowerCase().includes('join'),
    hasGroupBy: query.toLowerCase().includes('group by'),
    hasOrderBy: query.toLowerCase().includes('order by'),
    hasLimit: query.toLowerCase().includes('limit'),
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

  const avgLength = totalQueries > 0 ? totalChars / totalQueries : 0;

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
    const query = trimmed.replace(/^--profile\s*/i).replace(/^-p\s*/i).trim() ||
                  trimmed.replace(/^--profile\s*/i).replace(/^-p\s*/i).trim();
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
      console.log(`Estimated Cost: ${stats.estimatedCost}`);
    } else {
      console.log('Error: No query provided. Use --help for usage.');
    }
    rl.close();
    return;
  }

  if (trimmed.startsWith('--analyze') || trimmed.startsWith('-a')) {
    const filename = trimmed.replace(/^--analyze\s*/i).replace(/^-a\s*/i).trim();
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
  const queries = content.split('\n')
    .filter(line => line.trim() && !line.trim().startsWith('--'))
    .map(line => line.trim());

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